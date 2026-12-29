-- Applied live as migration 20261227123809.
CREATE OR REPLACE FUNCTION private.list_order_refund_requests(p_limit integer DEFAULT 50)
RETURNS TABLE(id uuid,order_id uuid,requester_id uuid,reason text,status text,
  refund_amount_irr bigint,requested_at timestamptz,updated_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  RETURN QUERY
  SELECT r.id,r.order_id,r.requester_id,r.reason,r.status,r.refund_amount_irr,r.requested_at,r.updated_at
  FROM private.payment_refund_requests r
  ORDER BY r.requested_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit,50),1),100);
END;
$function$;
GRANT USAGE ON SCHEMA private TO authenticated;
REVOKE ALL ON FUNCTION private.list_order_refund_requests(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.list_order_refund_requests(integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_order_refund_requests(p_limit integer DEFAULT 50)
RETURNS TABLE(id uuid,order_id uuid,requester_id uuid,reason text,status text,
  refund_amount_irr bigint,requested_at timestamptz,updated_at timestamptz)
LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT * FROM private.list_order_refund_requests(p_limit); $function$;
REVOKE ALL ON FUNCTION public.list_order_refund_requests(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_order_refund_requests(integer) TO authenticated;
