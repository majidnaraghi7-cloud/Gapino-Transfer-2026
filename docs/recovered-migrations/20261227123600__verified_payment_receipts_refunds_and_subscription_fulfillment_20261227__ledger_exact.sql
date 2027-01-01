-- Provider-neutral payment receipt, subscription fulfillment and refund ledger.
-- Provider-specific signature verification remains in the trusted Edge Function.

ALTER TABLE public.gold_subscriptions
  ADD COLUMN IF NOT EXISTS source_order_id uuid
  REFERENCES public.store_orders(id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS gold_subscriptions_source_order_unique
ON public.gold_subscriptions(source_order_id)
WHERE source_order_id IS NOT NULL;

ALTER TABLE public.gold_subscriptions
  DROP CONSTRAINT IF EXISTS gold_subscriptions_plan_key_check;
ALTER TABLE public.gold_subscriptions
  ADD CONSTRAINT gold_subscriptions_plan_key_check
  CHECK (plan_key = ANY (ARRAY['gold_monthly','gold_yearly','gold_lifetime']));

ALTER TABLE public.gold_subscriptions
  DROP CONSTRAINT IF EXISTS gold_subscriptions_period_policy_chk;
ALTER TABLE public.gold_subscriptions
  ADD CONSTRAINT gold_subscriptions_period_policy_chk
  CHECK (
    status <> 'active'
    OR (
      starts_at IS NOT NULL
      AND (
        (is_lifetime = true AND ends_at IS NULL
          AND grant_source = ANY (ARRAY['purchase','gift','founder_grant','admin_grant']))
        OR
        (is_lifetime = false AND ends_at IS NOT NULL AND ends_at > starts_at)
      )
    )
  );

CREATE TABLE IF NOT EXISTS private.payment_provider_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider text NOT NULL CHECK (char_length(provider) BETWEEN 2 AND 50),
  provider_event_id text NOT NULL CHECK (char_length(provider_event_id) BETWEEN 1 AND 200),
  event_type text NOT NULL CHECK (event_type IN ('payment', 'refund')),
  order_id uuid NOT NULL REFERENCES public.store_orders(id) ON DELETE RESTRICT,
  payload_sha256 text NOT NULL CHECK (payload_sha256 ~ '^[0-9a-fA-F]{64}$'),
  status text NOT NULL DEFAULT 'processing'
    CHECK (status IN ('processing', 'processed', 'rejected')),
  received_at timestamptz NOT NULL DEFAULT now(),
  processed_at timestamptz,
  UNIQUE(provider, provider_event_id)
);

CREATE TABLE IF NOT EXISTS private.payment_receipts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL UNIQUE REFERENCES public.store_orders(id) ON DELETE RESTRICT,
  provider text NOT NULL,
  provider_reference text NOT NULL,
  provider_event_id text NOT NULL,
  amount_irr bigint NOT NULL CHECK (amount_irr > 0),
  currency_code text NOT NULL DEFAULT 'IRR' CHECK (currency_code = 'IRR'),
  payload_sha256 text NOT NULL CHECK (payload_sha256 ~ '^[0-9a-fA-F]{64}$'),
  verified_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(provider, provider_reference),
  UNIQUE(provider, provider_event_id)
);

CREATE TABLE IF NOT EXISTS private.payment_refund_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.store_orders(id) ON DELETE RESTRICT,
  requester_id uuid NOT NULL,
  reason text NOT NULL CHECK (char_length(reason) BETWEEN 3 AND 500),
  status text NOT NULL DEFAULT 'requested'
    CHECK (status IN ('requested', 'approved', 'rejected', 'processing', 'completed', 'failed')),
  refund_amount_irr bigint NOT NULL CHECK (refund_amount_irr > 0),
  provider_refund_reference text,
  requested_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid,
  reviewed_at timestamptz,
  completed_at timestamptz
);

CREATE UNIQUE INDEX IF NOT EXISTS payment_refund_one_open_request_per_order
ON private.payment_refund_requests(order_id)
WHERE status IN ('requested', 'approved', 'processing');

CREATE TABLE IF NOT EXISTS private.payment_refund_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  refund_request_id uuid NOT NULL REFERENCES private.payment_refund_requests(id) ON DELETE RESTRICT,
  actor_id uuid NOT NULL,
  previous_status text NOT NULL,
  new_status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE private.payment_provider_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.payment_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.payment_refund_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.payment_refund_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.payment_provider_events, private.payment_receipts,
  private.payment_refund_requests, private.payment_refund_audit
FROM PUBLIC, anon, authenticated, service_role;

GRANT USAGE ON SCHEMA private TO authenticated, service_role;

CREATE OR REPLACE FUNCTION private.record_verified_payment(
  p_order_id uuid,
  p_provider text,
  p_provider_reference text,
  p_provider_event_id text,
  p_amount_irr bigint,
  p_payload_sha256 text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_order public.store_orders%ROWTYPE;
  v_event_id uuid;
  v_inserted integer;
  v_now timestamptz := now();
  v_recipient uuid;
  v_grant_source text;
  v_duration_days integer;
  v_is_lifetime boolean;
  v_start timestamptz;
  v_end timestamptz;
  v_coin_amount bigint;
  v_package_key text;
  v_balance bigint;
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING errcode = '42501';
  END IF;
  IF p_order_id IS NULL OR p_amount_irr IS NULL OR p_amount_irr <= 0
     OR nullif(btrim(p_provider), '') IS NULL
     OR nullif(btrim(p_provider_reference), '') IS NULL
     OR nullif(btrim(p_provider_event_id), '') IS NULL
     OR p_payload_sha256 !~ '^[0-9a-fA-F]{64}$' THEN
    RAISE EXCEPTION 'Invalid verified payment payload';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_order_id::text || ':payment', 0)
  );

  SELECT * INTO v_order
  FROM public.store_orders
  WHERE id = p_order_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  INSERT INTO private.payment_provider_events(
    provider, provider_event_id, event_type, order_id, payload_sha256, status
  )
  VALUES (
    btrim(p_provider), btrim(p_provider_event_id), 'payment',
    p_order_id, lower(p_payload_sha256), 'processing'
  )
  ON CONFLICT (provider, provider_event_id) DO NOTHING;
  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  IF v_inserted = 0 THEN
    IF EXISTS (
      SELECT 1 FROM private.payment_provider_events e
      WHERE e.provider = btrim(p_provider)
        AND e.provider_event_id = btrim(p_provider_event_id)
        AND e.order_id = p_order_id
        AND e.payload_sha256 = lower(p_payload_sha256)
        AND e.status = 'processed'
    ) THEN
      RETURN jsonb_build_object('status', 'already_processed', 'order_id', p_order_id);
    END IF;
    RAISE EXCEPTION 'Provider event ID was reused with different content';
  END IF;

  IF v_order.status = 'paid' AND EXISTS (
    SELECT 1 FROM private.payment_receipts r
    WHERE r.order_id = p_order_id
      AND r.provider = btrim(p_provider)
      AND r.provider_reference = btrim(p_provider_reference)
      AND r.amount_irr = p_amount_irr
  ) THEN
    UPDATE private.payment_provider_events
    SET status = 'processed', processed_at = v_now
    WHERE provider = btrim(p_provider)
      AND provider_event_id = btrim(p_provider_event_id);
    RETURN jsonb_build_object('status', 'already_processed', 'order_id', p_order_id);
  END IF;

  IF v_order.status <> 'pending' THEN
    RAISE EXCEPTION 'Order is not awaiting payment';
  END IF;
  IF v_order.currency_code <> 'IRR' OR v_order.amount_irr <> p_amount_irr THEN
    RAISE EXCEPTION 'Verified amount or currency does not match the order';
  END IF;

  INSERT INTO private.payment_receipts(
    order_id, provider, provider_reference, provider_event_id,
    amount_irr, currency_code, payload_sha256, verified_at
  )
  VALUES (
    p_order_id, btrim(p_provider), btrim(p_provider_reference),
    btrim(p_provider_event_id), p_amount_irr, 'IRR',
    lower(p_payload_sha256), v_now
  );

  UPDATE public.store_orders
  SET status = 'paid',
      payment_provider = btrim(p_provider),
      provider_reference = btrim(p_provider_reference),
      paid_at = v_now
  WHERE id = p_order_id;

  v_recipient := coalesce(v_order.recipient_id, v_order.purchaser_id);
  v_grant_source := CASE
    WHEN v_recipient = v_order.purchaser_id THEN 'purchase'
    ELSE 'gift'
  END;

  IF v_order.order_type = 'gold_subscription' THEN
    v_duration_days := nullif(v_order.product_snapshot ->> 'duration_days', '')::integer;
    v_is_lifetime := coalesce((v_order.product_snapshot ->> 'is_lifetime')::boolean, false);

    IF v_is_lifetime THEN
      INSERT INTO public.gold_subscriptions(
        user_id, plan_key, status, starts_at, ends_at, is_lifetime,
        payment_reference, grant_source, source_order_id
      )
      VALUES (
        v_recipient, v_order.plan_key, 'active', v_now, NULL, true,
        btrim(p_provider_reference), v_grant_source, p_order_id
      );
    ELSE
      IF v_duration_days IS NULL OR v_duration_days <= 0 THEN
        RAISE EXCEPTION 'Subscription duration snapshot is invalid';
      END IF;
      SELECT greatest(v_now, coalesce(max(s.ends_at), v_now))
      INTO v_start
      FROM public.gold_subscriptions s
      WHERE s.user_id = v_recipient
        AND s.status = 'active'
        AND s.is_lifetime = false
        AND s.ends_at > v_now;

      v_end := v_start + pg_catalog.make_interval(days => v_duration_days);
      INSERT INTO public.gold_subscriptions(
        user_id, plan_key, status, starts_at, ends_at, is_lifetime,
        payment_reference, grant_source, source_order_id
      )
      VALUES (
        v_recipient, v_order.plan_key, 'active', v_start, v_end, false,
        btrim(p_provider_reference), v_grant_source, p_order_id
      );
    END IF;

  ELSIF v_order.order_type = 'coin_package' THEN
    v_coin_amount := nullif(v_order.product_snapshot ->> 'coin_amount', '')::bigint;
    v_package_key := coalesce(v_order.product_snapshot ->> 'package_key', 'coin package');
    IF v_coin_amount IS NULL OR v_coin_amount <= 0 THEN
      RAISE EXCEPTION 'Coin package snapshot is invalid';
    END IF;

    INSERT INTO public.wallet_accounts(user_id, balance)
    VALUES (v_recipient, 0)
    ON CONFLICT (user_id) DO NOTHING;

    UPDATE public.wallet_accounts
    SET balance = balance + v_coin_amount,
        updated_at = v_now
    WHERE user_id = v_recipient
    RETURNING balance INTO v_balance;

    INSERT INTO public.gold_transactions(
      user_id, amount, balance_after, transaction_type,
      description, reference_id, idempotency_key
    )
    VALUES (
      v_recipient, v_coin_amount, v_balance, 'purchase',
      left('خرید بسته ' || v_package_key, 200),
      p_order_id, p_order_id
    );
  ELSE
    RAISE EXCEPTION 'Unsupported paid order type';
  END IF;

  UPDATE private.payment_provider_events
  SET status = 'processed', processed_at = v_now
  WHERE provider = btrim(p_provider)
    AND provider_event_id = btrim(p_provider_event_id);

  RETURN jsonb_build_object(
    'status', 'paid',
    'order_id', p_order_id,
    'amount_irr', p_amount_irr,
    'currency_code', 'IRR',
    'provider_reference', btrim(p_provider_reference)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION private.request_order_refund(
  p_order_id uuid,
  p_reason text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_order public.store_orders%ROWTYPE;
  v_receipt private.payment_receipts%ROWTYPE;
  v_existing private.payment_refund_requests%ROWTYPE;
  v_created private.payment_refund_requests%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  IF p_order_id IS NULL OR char_length(btrim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 500 THEN
    RAISE EXCEPTION 'Invalid refund request';
  END IF;

  SELECT * INTO v_order FROM public.store_orders
  WHERE id = p_order_id AND purchaser_id = v_user
  FOR UPDATE;
  IF NOT FOUND OR v_order.status <> 'paid' THEN
    RAISE EXCEPTION 'Paid order owned by this account was not found';
  END IF;

  SELECT * INTO v_receipt FROM private.payment_receipts
  WHERE order_id = p_order_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Verified payment receipt not found'; END IF;

  SELECT * INTO v_existing FROM private.payment_refund_requests
  WHERE order_id = p_order_id
    AND status IN ('requested', 'approved', 'processing')
  ORDER BY requested_at DESC LIMIT 1;
  IF FOUND THEN
    RETURN jsonb_build_object(
      'id', v_existing.id, 'status', v_existing.status,
      'amount_irr', v_existing.refund_amount_irr, 'already_open', true
    );
  END IF;

  INSERT INTO private.payment_refund_requests(
    order_id, requester_id, reason, refund_amount_irr
  )
  VALUES (p_order_id, v_user, btrim(p_reason), v_receipt.amount_irr)
  RETURNING * INTO v_created;

  RETURN jsonb_build_object(
    'id', v_created.id, 'status', v_created.status,
    'amount_irr', v_created.refund_amount_irr, 'already_open', false
  );
END;
$function$;

CREATE OR REPLACE FUNCTION private.get_my_refund_requests()
RETURNS TABLE (
  id uuid,
  order_id uuid,
  reason text,
  status text,
  refund_amount_irr bigint,
  requested_at timestamptz,
  updated_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT r.id, r.order_id, r.reason, r.status, r.refund_amount_irr,
         r.requested_at, r.updated_at
  FROM private.payment_refund_requests r
  WHERE r.requester_id = auth.uid()
  ORDER BY r.requested_at DESC
  LIMIT 50;
$function$;

CREATE OR REPLACE FUNCTION private.review_order_refund(
  p_request_id uuid,
  p_status text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_row private.payment_refund_requests%ROWTYPE;
  v_old_status text;
BEGIN
  IF v_actor IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  IF p_request_id IS NULL OR p_status NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Invalid refund review request';
  END IF;

  SELECT * INTO v_row FROM private.payment_refund_requests
  WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_row.status <> 'requested' THEN
    RAISE EXCEPTION 'Refund request is not awaiting review';
  END IF;
  v_old_status := v_row.status;

  UPDATE private.payment_refund_requests
  SET status = p_status, reviewed_by = v_actor,
      reviewed_at = now(), updated_at = now()
  WHERE id = p_request_id
  RETURNING * INTO v_row;

  INSERT INTO private.payment_refund_audit(
    refund_request_id, actor_id, previous_status, new_status
  )
  VALUES (p_request_id, v_actor, v_old_status, p_status);

  RETURN jsonb_build_object('id', v_row.id, 'status', v_row.status);
END;
$function$;

CREATE OR REPLACE FUNCTION private.record_verified_refund(
  p_request_id uuid,
  p_provider text,
  p_provider_refund_reference text,
  p_provider_event_id text,
  p_amount_irr bigint,
  p_payload_sha256 text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_request private.payment_refund_requests%ROWTYPE;
  v_order public.store_orders%ROWTYPE;
  v_receipt private.payment_receipts%ROWTYPE;
  v_event_inserted integer;
  v_coin_amount bigint;
  v_balance bigint;
  v_now timestamptz := now();
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING errcode = '42501';
  END IF;
  IF p_request_id IS NULL OR p_amount_irr IS NULL OR p_amount_irr <= 0
     OR nullif(btrim(p_provider), '') IS NULL
     OR nullif(btrim(p_provider_refund_reference), '') IS NULL
     OR nullif(btrim(p_provider_event_id), '') IS NULL
     OR p_payload_sha256 !~ '^[0-9a-fA-F]{64}$' THEN
    RAISE EXCEPTION 'Invalid verified refund payload';
  END IF;

  SELECT * INTO v_request FROM private.payment_refund_requests
  WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_request.status NOT IN ('approved', 'processing') THEN
    RAISE EXCEPTION 'Refund request is not approved for processing';
  END IF;
  IF v_request.refund_amount_irr <> p_amount_irr THEN
    RAISE EXCEPTION 'Refund amount does not match the approved amount';
  END IF;

  SELECT * INTO v_order FROM public.store_orders
  WHERE id = v_request.order_id FOR UPDATE;
  SELECT * INTO v_receipt FROM private.payment_receipts
  WHERE order_id = v_request.order_id;
  IF NOT FOUND OR v_order.status <> 'paid' THEN
    RAISE EXCEPTION 'Paid order receipt is unavailable';
  END IF;

  INSERT INTO private.payment_provider_events(
    provider, provider_event_id, event_type, order_id, payload_sha256, status
  )
  VALUES (
    btrim(p_provider), btrim(p_provider_event_id), 'refund',
    v_order.id, lower(p_payload_sha256), 'processing'
  )
  ON CONFLICT (provider, provider_event_id) DO NOTHING;
  GET DIAGNOSTICS v_event_inserted = ROW_COUNT;
  IF v_event_inserted = 0 THEN
    IF EXISTS (
      SELECT 1 FROM private.payment_provider_events e
      WHERE e.provider = btrim(p_provider)
        AND e.provider_event_id = btrim(p_provider_event_id)
        AND e.order_id = v_order.id
        AND e.event_type = 'refund'
        AND e.payload_sha256 = lower(p_payload_sha256)
        AND e.status = 'processed'
    ) THEN
      RETURN jsonb_build_object('status', 'already_processed', 'refund_request_id', p_request_id);
    END IF;
    RAISE EXCEPTION 'Refund event ID was reused with different content';
  END IF;

  IF v_order.order_type = 'gold_subscription' THEN
    UPDATE public.gold_subscriptions
    SET status = 'cancelled', updated_at = v_now
    WHERE source_order_id = v_order.id AND status = 'active';
  ELSIF v_order.order_type = 'coin_package' THEN
    v_coin_amount := nullif(v_order.product_snapshot ->> 'coin_amount', '')::bigint;
    SELECT balance INTO v_balance FROM public.wallet_accounts
    WHERE user_id = v_order.recipient_id FOR UPDATE;
    IF v_coin_amount IS NULL OR v_balance IS NULL OR v_balance < v_coin_amount THEN
      RAISE EXCEPTION 'Purchased coins were already spent; manual refund review is required';
    END IF;
    UPDATE public.wallet_accounts
    SET balance = balance - v_coin_amount, updated_at = v_now
    WHERE user_id = v_order.recipient_id
    RETURNING balance INTO v_balance;

    INSERT INTO public.gold_transactions(
      user_id, amount, balance_after, transaction_type,
      description, reference_id, idempotency_key
    )
    VALUES (
      v_order.recipient_id, -v_coin_amount, v_balance, 'refund',
      'بازگشت بسته سکه', v_order.id, p_request_id
    );
  ELSE
    RAISE EXCEPTION 'Unsupported order type for automatic refund';
  END IF;

  UPDATE public.store_orders
  SET status = 'refunded'
  WHERE id = v_order.id;

  UPDATE private.payment_refund_requests
  SET status = 'completed',
      provider_refund_reference = btrim(p_provider_refund_reference),
      completed_at = v_now,
      updated_at = v_now
  WHERE id = p_request_id;

  UPDATE private.payment_provider_events
  SET status = 'processed', processed_at = v_now
  WHERE provider = btrim(p_provider)
    AND provider_event_id = btrim(p_provider_event_id);

  RETURN jsonb_build_object(
    'status', 'completed',
    'refund_request_id', p_request_id,
    'order_id', v_order.id,
    'amount_irr', p_amount_irr
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.request_order_refund(p_order_id uuid, p_reason text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT private.request_order_refund(p_order_id, p_reason);
$function$;

CREATE OR REPLACE FUNCTION public.get_my_refund_requests()
RETURNS TABLE (
  id uuid, order_id uuid, reason text, status text,
  refund_amount_irr bigint, requested_at timestamptz, updated_at timestamptz
)
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT * FROM private.get_my_refund_requests();
$function$;

CREATE OR REPLACE FUNCTION public.review_order_refund(p_request_id uuid, p_status text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT private.review_order_refund(p_request_id, p_status);
$function$;

CREATE OR REPLACE FUNCTION public.record_verified_payment(
  p_order_id uuid, p_provider text, p_provider_reference text,
  p_provider_event_id text, p_amount_irr bigint, p_payload_sha256 text
)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT private.record_verified_payment(
    p_order_id, p_provider, p_provider_reference,
    p_provider_event_id, p_amount_irr, p_payload_sha256
  );
$function$;

CREATE OR REPLACE FUNCTION public.record_verified_refund(
  p_request_id uuid, p_provider text, p_provider_refund_reference text,
  p_provider_event_id text, p_amount_irr bigint, p_payload_sha256 text
)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT private.record_verified_refund(
    p_request_id, p_provider, p_provider_refund_reference,
    p_provider_event_id, p_amount_irr, p_payload_sha256
  );
$function$;

REVOKE ALL ON FUNCTION private.record_verified_payment(uuid,text,text,text,bigint,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.record_verified_refund(uuid,text,text,text,bigint,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.request_order_refund(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.get_my_refund_requests() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.review_order_refund(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.record_verified_payment(uuid,text,text,text,bigint,text) TO service_role;
GRANT EXECUTE ON FUNCTION private.record_verified_refund(uuid,text,text,text,bigint,text) TO service_role;
GRANT EXECUTE ON FUNCTION private.request_order_refund(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.get_my_refund_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION private.review_order_refund(uuid,text) TO authenticated;

REVOKE ALL ON FUNCTION public.request_order_refund(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_my_refund_requests() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.review_order_refund(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.record_verified_payment(uuid,text,text,text,bigint,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.record_verified_refund(uuid,text,text,text,bigint,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.request_order_refund(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_refund_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.review_order_refund(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_verified_payment(uuid,text,text,text,bigint,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.record_verified_refund(uuid,text,text,text,bigint,text) TO service_role;
