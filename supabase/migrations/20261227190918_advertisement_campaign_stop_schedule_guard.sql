-- Keep cancelled campaign timestamps strictly ordered even when stop follows
-- resume within the same transaction timestamp.
do $migration$
declare v_def text;
begin
 v_def:=pg_get_functiondef('public.manage_advertisement_campaign(uuid,text)'::regprocedure);
 v_def:=replace(v_def,
  'ends_at=t,paused_remaining_seconds=0,updated_at=t where id=p_campaign_id;',
  'ends_at=greatest(t,coalesce(starts_at,t)+interval ''1 microsecond''),paused_remaining_seconds=0,updated_at=t where id=p_campaign_id;');
 if position('ends_at=greatest(t,coalesce(starts_at,t)+interval ''1 microsecond'')' in v_def)=0 then
  raise exception 'Could not patch campaign stop schedule guard';
 end if;
 execute v_def;
end;$migration$;
