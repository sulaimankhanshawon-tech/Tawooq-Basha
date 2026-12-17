-- Restaurant-wide customer welcome cover photo settings and public storage.
create table if not exists public.restaurant_settings (
  id integer primary key default 1 check (id = 1),
  cover_image_url text,
  updated_at timestamptz not null default now()
);
insert into public.restaurant_settings(id) values (1) on conflict (id) do nothing;

alter table public.restaurant_settings enable row level security;
drop policy if exists "public can read restaurant settings" on public.restaurant_settings;
create policy "public can read restaurant settings" on public.restaurant_settings
for select to anon, authenticated using (true);
drop policy if exists "admins manage restaurant settings" on public.restaurant_settings;
create policy "admins manage restaurant settings" on public.restaurant_settings
for all to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('restaurant-assets', 'restaurant-assets', true, 5242880, array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do update set public = true, file_size_limit = 5242880, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "public can view restaurant assets" on storage.objects;
create policy "public can view restaurant assets" on storage.objects
for select to anon, authenticated using (bucket_id = 'restaurant-assets');
drop policy if exists "admins upload restaurant assets" on storage.objects;
create policy "admins upload restaurant assets" on storage.objects
for insert to authenticated with check (
  bucket_id = 'restaurant-assets'
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);
drop policy if exists "admins update restaurant assets" on storage.objects;
create policy "admins update restaurant assets" on storage.objects
for update to authenticated using (
  bucket_id = 'restaurant-assets'
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
) with check (
  bucket_id = 'restaurant-assets'
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);
drop policy if exists "admins delete restaurant assets" on storage.objects;
create policy "admins delete restaurant assets" on storage.objects
for delete to authenticated using (
  bucket_id = 'restaurant-assets'
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);
