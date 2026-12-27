-- Hour-accurate advertisement packages, owner campaign controls and reporting.
begin;
alter table public.advertisement_packages add column if not exists duration_hours integer;
update public.advertisement_packages set duration_hours=duration_days*24 where duration_hours is null;
alter table public.advertisement_packages alter column duration_hours set not null, alter column duration_hours set default 24;
alter table public.advertisement_packages drop constraint if exists advertisement_packages_duration_hours_chk,
 add constraint advertisement_packages_duration_hours_chk check(duration_hours between 1 and 8760);
alter table public.advertisement_campaigns
 add column if not exists duration_hours_snapshot integer,
 add column if not exists paused_remaining_seconds bigint not null default 0;
update public.advertisement_campaigns set duration_hours_snapshot=duration_days_snapshot*24 where duration_hours_snapshot is null;
alter table public.advertisement_campaigns alter column duration_hours_snapshot set not null, alter column duration_hours_snapshot set default 24;
alter table public.advertisement_campaigns
 drop constraint if exists advertisement_campaigns_duration_hours_snapshot_chk,
 add constraint advertisement_campaigns_duration_hours_snapshot_chk check(duration_hours_snapshot between 1 and 8760),
 drop constraint if exists advertisement_campaigns_paused_remaining_seconds_chk,
 add constraint advertisement_campaigns_paused_remaining_seconds_chk check(paused_remaining_seconds>=0);

drop function public.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer);
create function public.manage_advertisement_package(
 p_package_id uuid,p_package_key text,p_title text,p_description text,p_duration_hours integer,
 p_price_irr bigint,p_placement text,p_is_active boolean,p_display_priority integer
) returns uuid language plpgsql set search_path='' as $f$
declare v_id uuid;
begin
 if auth.uid() is null or not private.is_gapino_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
 if p_duration_hours is null or p_duration_hours not between 1 and 8760 or p_price_irr is null or p_price_irr<10000
 or p_placement<>'feed' or nullif(btrim(p_package_key),'') is null or char_length(p_package_key)>60
 or nullif(btrim(p_title),'') is null or char_length(p_title)>100 or char_length(coalesce(p_description,''))>1000
 or p_display_priority is null then raise exception 'Invalid advertisement package details'; end if;
 v_id:=private.manage_advertisement_package(p_package_id,p_package_key,p_title,p_description,
 greatest(1,ceil(p_duration_hours::numeric/24)::integer),p_price_irr,p_placement,p_is_active,p_display_priority);
 update public.advertisement_packages set duration_hours=p_duration_hours,updated_at=now() where id=v_id;
 return v_id;
end;$f$;
revoke all on function public.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) from public,anon;
grant execute on function public.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) to authenticated;

do $m$ declare v_oid oid; v_def text;
begin
 select p.oid into v_oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='create_checkout_order'
 and pg_get_function_identity_arguments(p.oid)='p_purchaser_id uuid, p_recipient_id uuid, p_order_type text, p_plan_key text, p_coin_package_id uuid, p_discount_code text, p_idempotency_key uuid, p_advertisement_campaign_id uuid' limit 1;
 if v_oid is null then raise exception 'Expected advertisement checkout overload was not found'; end if;
 v_def:=pg_get_functiondef(v_oid);
 v_def:=replace(v_def,'v_campaign.duration_days_snapshot <> v_package.duration_days',
 'v_campaign.duration_days_snapshot <> v_package.duration_days or v_campaign.duration_hours_snapshot <> v_package.duration_hours');
 v_def:=replace(v_def,'''duration_days'',v_package.duration_days,''placement'',v_package.placement',
 '''duration_days'',v_package.duration_days,''duration_hours'',v_package.duration_hours,''placement'',v_package.placement');
 if position('duration_hours_snapshot <> v_package.duration_hours' in v_def)=0 then raise exception 'Could not patch checkout duration validation'; end if;
 execute v_def;
 select p.oid into v_oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='record_verified_payment'
 and pg_get_function_identity_arguments(p.oid)='p_order_id uuid, p_provider text, p_provider_reference text, p_provider_event_id text, p_amount_irr bigint, p_payload_sha256 text' limit 1;
 if v_oid is null then raise exception 'Verified-payment function was not found'; end if;
 v_def:=pg_get_functiondef(v_oid);
 v_def:=replace(v_def,'v_ad_duration := v_ad_campaign.duration_days_snapshot;','v_ad_duration := v_ad_campaign.duration_hours_snapshot;');
 v_def:=replace(v_def,'v_ad_duration > 365','v_ad_duration > 8760');
 v_def:=replace(v_def,'make_interval(days=>v_ad_duration)','make_interval(hours=>v_ad_duration)');
 if position('make_interval(hours=>v_ad_duration)' in v_def)=0 then raise exception 'Could not patch payment fulfillment duration'; end if;
 execute v_def;
end;$m$;

create table if not exists public.advertisement_campaign_daily_metrics(
 campaign_id uuid not null references public.advertisement_campaigns(id) on delete cascade,
 owner_id uuid not null references auth.users(id) on delete cascade,
 metric_date date not null default (timezone('utc',now()))::date,
 impressions bigint not null default 0 check(impressions>=0),
 clicks bigint not null default 0 check(clicks>=0),
 updated_at timestamptz not null default now(),primary key(campaign_id,metric_date)
);
alter table public.advertisement_campaign_daily_metrics enable row level security;
revoke all on public.advertisement_campaign_daily_metrics from public,anon,authenticated;
create table if not exists private.advertisement_campaign_event_dedup(
 campaign_id uuid not null references public.advertisement_campaigns(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 event_type text not null check(event_type in ('impression','click')),
 event_date date not null,created_at timestamptz not null default now(),
 primary key(campaign_id,user_id,event_type,event_date)
);
revoke all on private.advertisement_campaign_event_dedup from public,anon,authenticated;

create or replace function public.track_advertisement_event(p_campaign_id uuid,p_event_type text)
returns boolean language plpgsql security definer set search_path='' as $f$
declare v_user uuid:=auth.uid(); v_owner uuid; v_inserted integer; v_day date:=(timezone('utc',now()))::date;
begin
 if v_user is null or p_campaign_id is null or p_event_type not in ('impression','click') then raise exception 'Invalid advertisement event' using errcode='22023'; end if;
 select c.owner_id into v_owner from public.advertisement_campaigns c join public.business_advertisements a on a.id=c.advertisement_id
 where c.id=p_campaign_id and c.status='active' and c.starts_at<=now() and c.ends_at>now() and a.status='approved';
 if not found then return false; end if;
 insert into private.advertisement_campaign_event_dedup(campaign_id,user_id,event_type,event_date)
 values(p_campaign_id,v_user,p_event_type,v_day) on conflict do nothing;
 get diagnostics v_inserted=row_count;
 if v_inserted=0 then return false; end if;
 insert into public.advertisement_campaign_daily_metrics(campaign_id,owner_id,metric_date,impressions,clicks)
 values(p_campaign_id,v_owner,v_day,case when p_event_type='impression' then 1 else 0 end,case when p_event_type='click' then 1 else 0 end)
 on conflict(campaign_id,metric_date) do update set
 impressions=public.advertisement_campaign_daily_metrics.impressions+excluded.impressions,
 clicks=public.advertisement_campaign_daily_metrics.clicks+excluded.clicks,updated_at=now();
 return true;
end;$f$;
revoke all on function public.track_advertisement_event(uuid,text) from public,anon;
grant execute on function public.track_advertisement_event(uuid,text) to authenticated;

create or replace function public.get_advertisement_campaign_analytics(p_campaign_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare v_owner uuid; v_impressions bigint; v_clicks bigint;
begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 select owner_id into v_owner from public.advertisement_campaigns where id=p_campaign_id;
 if not found or (v_owner<>auth.uid() and not private.is_gapino_owner()) then raise exception 'Campaign access denied' using errcode='42501'; end if;
 select coalesce(sum(impressions),0),coalesce(sum(clicks),0) into v_impressions,v_clicks from public.advertisement_campaign_daily_metrics where campaign_id=p_campaign_id;
 return jsonb_build_object('campaign_id',p_campaign_id,'impressions',v_impressions,'clicks',v_clicks,
 'ctr_percent',case when v_impressions=0 then 0 else round(v_clicks::numeric*100/v_impressions,2) end);
end;$f$;
revoke all on function public.get_advertisement_campaign_analytics(uuid) from public,anon;
grant execute on function public.get_advertisement_campaign_analytics(uuid) to authenticated;

create or replace function public.manage_advertisement_campaign(p_campaign_id uuid,p_action text)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare v public.advertisement_campaigns%rowtype; t timestamptz:=now(); remain bigint;
begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 select * into v from public.advertisement_campaigns where id=p_campaign_id and owner_id=auth.uid() for update;
 if not found then raise exception 'Campaign not found' using errcode='P0002'; end if;
 if p_action='pause' and v.status='active' then
  remain:=greatest(0,ceil(extract(epoch from (v.ends_at-t)))::bigint);
  update public.advertisement_campaigns set status='paused',paused_remaining_seconds=remain,ends_at=null,updated_at=t where id=p_campaign_id;
 elsif p_action='resume' and v.status='paused' then
  if v.paused_remaining_seconds<=0 then update public.advertisement_campaigns set status='completed',ends_at=t,paused_remaining_seconds=0,updated_at=t where id=p_campaign_id;
  else update public.advertisement_campaigns set status='active',starts_at=t,ends_at=t+make_interval(secs=>v.paused_remaining_seconds),paused_remaining_seconds=0,updated_at=t where id=p_campaign_id; end if;
 elsif p_action='stop' and v.status in ('active','paused') then
  update public.advertisement_campaigns set status='cancelled',ends_at=t,paused_remaining_seconds=0,updated_at=t where id=p_campaign_id;
 else raise exception 'Campaign action is not valid for its current status' using errcode='22023'; end if;
 return jsonb_build_object('campaign_id',p_campaign_id,'action',p_action,'status',(select status from public.advertisement_campaigns where id=p_campaign_id));
end;$f$;
revoke all on function public.manage_advertisement_campaign(uuid,text) from public,anon;
grant execute on function public.manage_advertisement_campaign(uuid,text) to authenticated;
commit;
