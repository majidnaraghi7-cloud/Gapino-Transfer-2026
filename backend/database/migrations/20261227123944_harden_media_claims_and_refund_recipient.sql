-- Applied live as migration 20261227123944.
ALTER TABLE private.media_cleanup_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.media_cleanup_claims FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.record_verified_refund(
  p_request_id uuid,p_provider text,p_provider_refund_reference text,
  p_provider_event_id text,p_amount_irr bigint,p_payload_sha256 text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_request private.payment_refund_requests%ROWTYPE;
  v_order public.store_orders%ROWTYPE;
  v_receipt private.payment_receipts%ROWTYPE;
  v_event_inserted integer;
  v_coin_amount bigint;
  v_recipient uuid;
  v_balance bigint;
  v_now timestamptz := now();
BEGIN
  IF coalesce(auth.role(),'') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING errcode = '42501';
  END IF;
  IF p_request_id IS NULL OR p_amount_irr IS NULL OR p_amount_irr <= 0
     OR nullif(btrim(p_provider),'') IS NULL
     OR nullif(btrim(p_provider_refund_reference),'') IS NULL
     OR nullif(btrim(p_provider_event_id),'') IS NULL
     OR p_payload_sha256 !~ '^[0-9a-fA-F]{64}$' THEN
    RAISE EXCEPTION 'Invalid verified refund payload';
  END IF;
  SELECT * INTO v_request FROM private.payment_refund_requests
  WHERE id=p_request_id FOR UPDATE;
  IF NOT FOUND OR v_request.status NOT IN ('approved','processing') THEN
    RAISE EXCEPTION 'Refund request is not approved for processing';
  END IF;
  IF v_request.refund_amount_irr <> p_amount_irr THEN
    RAISE EXCEPTION 'Refund amount does not match the approved amount';
  END IF;
  SELECT * INTO v_order FROM public.store_orders
  WHERE id=v_request.order_id FOR UPDATE;
  SELECT * INTO v_receipt FROM private.payment_receipts
  WHERE order_id=v_request.order_id;
  IF NOT FOUND OR v_order.status <> 'paid' THEN
    RAISE EXCEPTION 'Paid order receipt is unavailable';
  END IF;
  INSERT INTO private.payment_provider_events(
    provider,provider_event_id,event_type,order_id,payload_sha256,status
  ) VALUES (
    btrim(p_provider),btrim(p_provider_event_id),'refund',
    v_order.id,lower(p_payload_sha256),'processing'
  ) ON CONFLICT (provider,provider_event_id) DO NOTHING;
  GET DIAGNOSTICS v_event_inserted = ROW_COUNT;
  IF v_event_inserted = 0 THEN
    IF EXISTS (
      SELECT 1 FROM private.payment_provider_events e
      WHERE e.provider=btrim(p_provider)
        AND e.provider_event_id=btrim(p_provider_event_id)
        AND e.order_id=v_order.id AND e.event_type='refund'
        AND e.payload_sha256=lower(p_payload_sha256) AND e.status='processed'
    ) THEN
      RETURN jsonb_build_object('status','already_processed','refund_request_id',p_request_id);
    END IF;
    RAISE EXCEPTION 'Refund event ID was reused with different content';
  END IF;
  IF v_order.order_type='gold_subscription' THEN
    UPDATE public.gold_subscriptions SET status='cancelled',updated_at=v_now
    WHERE source_order_id=v_order.id AND status='active';
  ELSIF v_order.order_type='coin_package' THEN
    v_coin_amount := nullif(v_order.product_snapshot ->> 'coin_amount','')::bigint;
    v_recipient := coalesce(v_order.recipient_id,v_order.purchaser_id);
    SELECT balance INTO v_balance FROM public.wallet_accounts
    WHERE user_id=v_recipient FOR UPDATE;
    IF v_coin_amount IS NULL OR v_balance IS NULL OR v_balance < v_coin_amount THEN
      RAISE EXCEPTION 'Purchased coins were already spent; manual refund review is required';
    END IF;
    UPDATE public.wallet_accounts SET balance=balance-v_coin_amount,updated_at=v_now
    WHERE user_id=v_recipient RETURNING balance INTO v_balance;
    INSERT INTO public.gold_transactions(
      user_id,amount,balance_after,transaction_type,description,reference_id,idempotency_key
    ) VALUES (
      v_recipient,-v_coin_amount,v_balance,'refund','بازگشت بسته سکه',v_order.id,p_request_id
    );
  ELSE
    RAISE EXCEPTION 'Unsupported order type for automatic refund';
  END IF;
  UPDATE public.store_orders SET status='refunded' WHERE id=v_order.id;
  UPDATE private.payment_refund_requests
  SET status='completed',provider_refund_reference=btrim(p_provider_refund_reference),
      completed_at=v_now,updated_at=v_now
  WHERE id=p_request_id;
  UPDATE private.payment_provider_events SET status='processed',processed_at=v_now
  WHERE provider=btrim(p_provider) AND provider_event_id=btrim(p_provider_event_id);
  RETURN jsonb_build_object('status','completed','refund_request_id',p_request_id,
    'order_id',v_order.id,'amount_irr',p_amount_irr);
END;
$function$;
