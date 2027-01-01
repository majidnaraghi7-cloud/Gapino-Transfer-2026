
ALTER TABLE public.wallet_accounts
  ADD COLUMN IF NOT EXISTS purchased_balance bigint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS bonus_balance bigint NOT NULL DEFAULT 0;

-- Preserve every pre-existing coin: legacy balance is classified as purchased,
-- which is the conservative classification for refund eligibility.
UPDATE public.wallet_accounts
SET purchased_balance = balance,
    bonus_balance = 0
WHERE purchased_balance = 0
  AND bonus_balance = 0
  AND balance <> 0;

ALTER TABLE public.wallet_accounts
  DROP CONSTRAINT IF EXISTS wallet_accounts_balance_buckets_check;

ALTER TABLE public.wallet_accounts
  ADD CONSTRAINT wallet_accounts_balance_buckets_check
  CHECK (
    purchased_balance >= 0
    AND bonus_balance >= 0
    AND balance = purchased_balance + bonus_balance
  );

CREATE OR REPLACE FUNCTION private.apply_wallet_bucket_ledger_delta()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
  v_balance bigint;
  v_purchased bigint;
  v_bonus bigint;
  v_amount bigint := NEW.amount;
  v_take_bonus bigint;
  v_take_purchased bigint;
BEGIN
  IF v_amount IS NULL OR v_amount = 0 THEN
    RAISE EXCEPTION 'Wallet ledger amount must be non-zero';
  END IF;

  SELECT wa.balance, wa.purchased_balance, wa.bonus_balance
    INTO v_balance, v_purchased, v_bonus
  FROM public.wallet_accounts wa
  WHERE wa.user_id = NEW.user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Wallet account missing for ledger transaction';
  END IF;

  IF v_balance <> NEW.balance_after THEN
    RAISE EXCEPTION 'Wallet ledger balance does not match wallet account';
  END IF;

  IF v_amount > 0 THEN
    IF NEW.transaction_type IN ('purchase', 'refund') THEN
      v_purchased := v_purchased + v_amount;
    ELSIF NEW.transaction_type IN ('reward', 'admin_adjustment', 'gift_received') THEN
      v_bonus := v_bonus + v_amount;
    ELSE
      RAISE EXCEPTION 'Unsupported positive wallet transaction type: %', NEW.transaction_type;
    END IF;
  ELSE
    v_amount := -v_amount;

    IF NEW.transaction_type = 'refund' THEN
      IF v_purchased < v_amount THEN
        RAISE EXCEPTION 'Purchased coin balance is insufficient; manual refund review required';
      END IF;
      v_purchased := v_purchased - v_amount;
    ELSIF NEW.transaction_type IN ('purchase', 'gift_sent', 'admin_adjustment') THEN
      -- Spend promotional/bonus coins first; preserve purchased coins where possible.
      v_take_bonus := least(v_bonus, v_amount);
      v_take_purchased := v_amount - v_take_bonus;

      IF v_purchased < v_take_purchased THEN
        RAISE EXCEPTION 'Insufficient total coin balance';
      END IF;

      v_bonus := v_bonus - v_take_bonus;
      v_purchased := v_purchased - v_take_purchased;
    ELSE
      RAISE EXCEPTION 'Unsupported negative wallet transaction type: %', NEW.transaction_type;
    END IF;
  END IF;

  UPDATE public.wallet_accounts
  SET purchased_balance = v_purchased,
      bonus_balance = v_bonus
  WHERE user_id = NEW.user_id;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS gold_transactions_apply_wallet_buckets ON public.gold_transactions;
CREATE TRIGGER gold_transactions_apply_wallet_buckets
AFTER INSERT ON public.gold_transactions
FOR EACH ROW
EXECUTE FUNCTION private.apply_wallet_bucket_ledger_delta();

REVOKE ALL ON FUNCTION private.apply_wallet_bucket_ledger_delta() FROM PUBLIC, anon, authenticated;
