-- Restrict the new campaign checkout RPC to the authenticated Edge Function's service role.
revoke all on function public.create_checkout_order(uuid,uuid,text,text,uuid,text,uuid,uuid) from public, anon, authenticated;
grant execute on function public.create_checkout_order(uuid,uuid,text,text,uuid,text,uuid,uuid) to service_role;
