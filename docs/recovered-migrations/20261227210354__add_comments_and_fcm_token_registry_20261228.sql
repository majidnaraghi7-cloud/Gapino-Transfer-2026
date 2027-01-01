-- Add feed comments with post visibility inherited through the posts RLS policy.
-- Add private FCM device-token registry; Firebase delivery remains a separately
-- configured server worker and no service credentials are stored in SQL.

create table if not exists public.post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists post_comments_post_created_idx
  on public.post_comments (post_id, created_at);

alter table public.post_comments enable row level security;
drop policy if exists post_comments_select_visible on public.post_comments;
create policy post_comments_select_visible
  on public.post_comments for select to authenticated
  using (
    exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id
        and p.comments_enabled = true
    )
  );
drop policy if exists post_comments_insert_visible on public.post_comments;
create policy post_comments_insert_visible
  on public.post_comments for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id
        and p.comments_enabled = true
    )
  );
drop policy if exists post_comments_delete_own on public.post_comments;
create policy post_comments_delete_own
  on public.post_comments for delete to authenticated
  using (author_id = (select auth.uid()));
revoke all on public.post_comments from anon;
grant select, insert, delete on public.post_comments to authenticated;

create table if not exists private.device_push_tokens (
  token text primary key check (char_length(token) between 20 and 4096),
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
create index if not exists device_push_tokens_user_idx
  on private.device_push_tokens (user_id, last_seen_at desc);
alter table private.device_push_tokens enable row level security;
revoke all on private.device_push_tokens from anon, authenticated;
grant select, insert, update, delete on private.device_push_tokens to service_role;

create or replace function public.register_gapino_push_token(p_token text, p_platform text)
returns void language plpgsql security definer set search_path = ''
as $function$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_token is null or char_length(p_token) not between 20 and 4096
     or p_platform is null or p_platform not in ('android', 'ios', 'web') then
    raise exception 'Invalid push token registration';
  end if;
  insert into private.device_push_tokens(token, user_id, platform)
  values (p_token, v_user_id, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform,
        updated_at = now(), last_seen_at = now();
end;
$function$;

create or replace function public.unregister_gapino_push_token(p_token text)
returns void language plpgsql security definer set search_path = ''
as $function$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_token is null or char_length(p_token) not between 20 and 4096 then
    raise exception 'Invalid push token';
  end if;
  delete from private.device_push_tokens
  where token = p_token and user_id = v_user_id;
end;
$function$;

revoke all on function public.register_gapino_push_token(text, text) from public, anon;
revoke all on function public.unregister_gapino_push_token(text) from public, anon;
grant execute on function public.register_gapino_push_token(text, text) to authenticated;
grant execute on function public.unregister_gapino_push_token(text) to authenticated;
