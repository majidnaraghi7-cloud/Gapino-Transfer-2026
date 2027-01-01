
CREATE OR REPLACE FUNCTION private.prevent_group_owner_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $function$
BEGIN
  IF NEW.owner_id IS DISTINCT FROM OLD.owner_id THEN
    RAISE EXCEPTION
      'Group ownership transfer is not enabled; use a dedicated ownership-transfer workflow';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.prevent_group_owner_change() FROM PUBLIC;
REVOKE ALL ON FUNCTION private.prevent_group_owner_change() FROM anon, authenticated, service_role;

CREATE TRIGGER groups_prevent_owner_change
BEFORE UPDATE OF owner_id ON public.groups
FOR EACH ROW
EXECUTE FUNCTION private.prevent_group_owner_change();
