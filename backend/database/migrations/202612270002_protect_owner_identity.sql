-- Enforce immutable canonical founder identity fields.
-- Branch-only migration: NOT applied to the live Supabase project.
-- The owner record and its existing auth binding are preserved as-is.

begin;

create or replace function private.prevent_gapino_owner_identity_change()
returns trigger
language plpgsql
set search_path = pg_catalog, pg_temp
as $$
begin
  if new.owner_uuid is distinct from old.owner_uuid then
    raise exception 'Gapino owner UUID is immutable'
      using errcode = '42501';
  end if;

  if new.owner_name is distinct from old.owner_name then
    raise exception 'Gapino owner name is immutable'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function private.prevent_gapino_owner_identity_change()
  from public, anon, authenticated;

drop trigger if exists trg_gapino_owner_identity_immutable
  on private.app_owner;

create trigger trg_gapino_owner_identity_immutable
before update of owner_uuid, owner_name
on private.app_owner
for each row
execute function private.prevent_gapino_owner_identity_change();

commit;
