-- SARITA PHOTO: fix table privileges for authenticated wedding admins
-- Safe additive grants; existing rows and RLS policies remain unchanged.
grant usage on schema public to anon, authenticated;
grant select on public.wedding_clients to anon;
grant select, insert, update, delete on public.wedding_clients to authenticated;
grant select, insert on public.wedding_client_rsvps to anon, authenticated;
grant select, update, delete on public.wedding_client_rsvps to authenticated;
