
ALTER TABLE public.wallet_accounts
  DROP CONSTRAINT IF EXISTS wallet_accounts_balance_buckets_check;

CREATE OR REPLACE FUNCTION private.assert_wallet_bucket_balance()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
  v_balance bigint;
  v_purchased bigint;
  v_bonus bigint;
BEGIN
  SELECT balance,purchased_balance,bonus_balance
    INTO v_balance,v_purchased,v_bonus
  FROM public.wallet_accounts
  WHERE user_id = NEW.user_id;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  IF v_purchased < 0 OR v_bonus < 0 OR v_balance <> v_purchased + v_bonus THEN
    RAISE EXCEPTION 'Wallet bucket totals do not match the wallet balance';
  END IF;

  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION private.assert_wallet_bucket_balance() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS wallet_accounts_assert_bucket_balance ON public.wallet_accounts;
CREATE CONSTRAINT TRIGGER wallet_accounts_assert_bucket_balance
AFTER INSERT OR UPDATE ON public.wallet_accounts
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION private.assert_wallet_bucket_balance();
