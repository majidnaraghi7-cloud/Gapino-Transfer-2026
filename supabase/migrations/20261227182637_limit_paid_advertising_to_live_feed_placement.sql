-- Do not sell placements until their in-app delivery surfaces exist.
CREATE OR REPLACE FUNCTION private.manage_advertisement_package(p_package_id uuid, p_package_key text, p_title text, p_description text, p_duration_days integer, p_price_irr bigint, p_placement text, p_is_active boolean, p_display_priority integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id uuid;
begin
  if auth.uid() is null or not private.is_gapino_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
  if nullif(btrim(p_package_key),'') is null or char_length(p_package_key)>60
     or nullif(btrim(p_title),'') is null or char_length(p_title)>100
     or char_length(coalesce(p_description,''))>1000 or p_duration_days not between 1 and 365
     or p_price_irr is null or p_price_irr < 10000
     or p_placement <> 'feed' or p_display_priority is null then
    raise exception 'Invalid advertisement package details';
  end if;
  if p_package_id is null then
    insert into public.advertisement_packages(package_key,title,description,duration_days,price_irr,placement,is_active,display_priority)
    values(btrim(p_package_key),btrim(p_title),coalesce(p_description,''),p_duration_days,p_price_irr,p_placement,coalesce(p_is_active,false),p_display_priority)
    returning id into v_id;
  else
    update public.advertisement_packages set package_key=btrim(p_package_key),title=btrim(p_title),
      description=coalesce(p_description,''),duration_days=p_duration_days,price_irr=p_price_irr,
      placement=p_placement,is_active=coalesce(p_is_active,false),display_priority=p_display_priority,updated_at=now()
    where id=p_package_id returning id into v_id;
    if not found then raise exception 'Advertisement package not found'; end if;
  end if;
  return v_id;
end;
$function$
;
