-- Allow signed-in users to read only campaigns currently within their paid delivery window.
drop policy if exists advertisement_campaigns_select_active on public.advertisement_campaigns;
create policy advertisement_campaigns_select_active
  on public.advertisement_campaigns for select to authenticated
  using (status='active' and starts_at <= now() and ends_at > now());
