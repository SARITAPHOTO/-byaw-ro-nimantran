-- SARITA PHOTO: multi-template client manager (additive migration)
-- Requires public.admins(user_id uuid) created by the existing admin setup.
create extension if not exists pgcrypto;

create or replace function public.is_wedding_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admins a
    where a.user_id = auth.uid()
  );
$$;

create table if not exists public.wedding_clients (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]{3,60}$'),
  client_name text not null,
  groom_name text not null,
  bride_name text not null,
  wedding_date date,
  venue text,
  template_id text not null check (template_id in ('royal-haveli','padharo-mhare-des')),
  config jsonb not null default '{}'::jsonb,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.set_wedding_clients_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;
drop trigger if exists wedding_clients_updated_at on public.wedding_clients;
create trigger wedding_clients_updated_at before update on public.wedding_clients
for each row execute function public.set_wedding_clients_updated_at();

alter table public.wedding_clients enable row level security;
drop policy if exists "Admins manage wedding clients" on public.wedding_clients;
create policy "Admins manage wedding clients" on public.wedding_clients
for all to authenticated using (public.is_wedding_admin()) with check (public.is_wedding_admin());
drop policy if exists "Public reads published wedding clients" on public.wedding_clients;
create policy "Public reads published wedding clients" on public.wedding_clients
for select to anon, authenticated using (status = 'published');

create table if not exists public.wedding_client_rsvps (
  id uuid primary key default gen_random_uuid(),
  wedding_client_id uuid not null references public.wedding_clients(id) on delete cascade,
  guest_name text not null,
  attending boolean not null default true,
  guest_count integer not null default 1 check (guest_count between 1 and 30),
  message text,
  created_at timestamptz not null default now()
);
alter table public.wedding_client_rsvps enable row level security;
drop policy if exists "Public can submit client RSVP" on public.wedding_client_rsvps;
create policy "Public can submit client RSVP" on public.wedding_client_rsvps
for insert to anon, authenticated with check (
  exists (select 1 from public.wedding_clients w where w.id = wedding_client_id and w.status = 'published')
);
drop policy if exists "Admins read client RSVPs" on public.wedding_client_rsvps;
create policy "Admins read client RSVPs" on public.wedding_client_rsvps
for select to authenticated using (public.is_wedding_admin());

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('wedding-client-media','wedding-client-media',true,52428800,array['image/jpeg','image/png','image/webp','audio/mpeg','audio/mp4','video/mp4'])
on conflict (id) do nothing;

drop policy if exists "Admins upload wedding client media" on storage.objects;
create policy "Admins upload wedding client media" on storage.objects
for insert to authenticated with check (bucket_id = 'wedding-client-media' and public.is_wedding_admin());
drop policy if exists "Admins update wedding client media" on storage.objects;
create policy "Admins update wedding client media" on storage.objects
for update to authenticated using (bucket_id = 'wedding-client-media' and public.is_wedding_admin()) with check (bucket_id = 'wedding-client-media' and public.is_wedding_admin());
drop policy if exists "Admins delete wedding client media" on storage.objects;
create policy "Admins delete wedding client media" on storage.objects
for delete to authenticated using (bucket_id = 'wedding-client-media' and public.is_wedding_admin());
