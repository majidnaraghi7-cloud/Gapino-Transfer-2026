-- Permit signed-in Gapino clients to publish and observe only the
-- global online-presence topic. No broadcast or arbitrary topic access is granted.
create policy "gapino_authenticated_global_presence_read"
on realtime.messages
for select
to authenticated
using (
  extension = 'presence'
  and realtime.topic() = 'presence:global'
);

create policy "gapino_authenticated_global_presence_track"
on realtime.messages
for insert
to authenticated
with check (
  extension = 'presence'
  and realtime.topic() = 'presence:global'
);
