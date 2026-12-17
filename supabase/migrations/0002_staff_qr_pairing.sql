-- QR-only staff device pairing. Run after 0001_initial.sql.
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('staff','admin','kitchen','cashier'));

create table if not exists public.staff_qr_tokens (
  id uuid primary key default gen_random_uuid(),
  token_hash text not null unique,
  staff_role text not null check (staff_role in ('cashier','kitchen')),
  expires_at timestamptz not null default now() + interval '15 minutes',
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.staff_qr_tokens enable row level security;
revoke all on public.staff_qr_tokens from anon, authenticated;

create or replace function public.is_restaurant_operator()
returns boolean language sql stable security definer set search_path = ''
as $$ select exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','cashier')); $$;

-- Cashiers can operate orders/menu/offers, but cannot administer staff profiles or issue QR codes.
drop policy if exists "admin manage categories" on public.categories;
create policy "operator manage categories" on public.categories for all to authenticated using(public.is_restaurant_operator()) with check(public.is_restaurant_operator());
drop policy if exists "admin manage products" on public.products;
create policy "operator manage products" on public.products for all to authenticated using(public.is_restaurant_operator()) with check(public.is_restaurant_operator());
drop policy if exists "admin manage offers" on public.offers;
create policy "operator manage offers" on public.offers for all to authenticated using(public.is_restaurant_operator()) with check(public.is_restaurant_operator());
drop policy if exists "admin read orders" on public.orders;
create policy "operator read orders" on public.orders for select to authenticated using(public.is_restaurant_operator());
drop policy if exists "admin update orders" on public.orders;
create policy "operator update orders" on public.orders for update to authenticated using(public.is_restaurant_operator()) with check(public.is_restaurant_operator());
drop policy if exists "admin read order items" on public.order_items;
create policy "operator read order items" on public.order_items for select to authenticated using(public.is_restaurant_operator());
drop policy if exists "admin upload menu images" on storage.objects;
create policy "operator upload menu images" on storage.objects for insert to authenticated with check(bucket_id='menu-images' and public.is_restaurant_operator());
drop policy if exists "admin update menu images" on storage.objects;
create policy "operator update menu images" on storage.objects for update to authenticated using(bucket_id='menu-images' and public.is_restaurant_operator()) with check(bucket_id='menu-images' and public.is_restaurant_operator());


drop policy if exists "public read available products" on public.products;
create policy "public read available products" on public.products for select to anon,authenticated using(is_available or public.is_restaurant_operator());
drop policy if exists "public read active offers" on public.offers;
create policy "public read active offers" on public.offers for select to anon,authenticated using((is_active and expires_at>now()) or public.is_restaurant_operator());

create or replace function public.issue_staff_qr_token(p_role text)
returns text language plpgsql security definer set search_path = ''
as $$
declare v_token text;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='admin') then
   raise exception 'Only an administrator can create staff QR codes';
 end if;
 if p_role not in ('cashier','kitchen') then raise exception 'Invalid staff role'; end if;
 v_token:=encode(extensions.gen_random_bytes(32),'hex');
 insert into public.staff_qr_tokens(token_hash,staff_role,created_by)
 values(encode(extensions.digest(v_token,'sha256'),'hex'),p_role,auth.uid());
 return v_token;
end;
$$;
revoke all on function public.issue_staff_qr_token(text) from public, anon;
grant execute on function public.issue_staff_qr_token(text) to authenticated;

create or replace function public.claim_staff_qr_token(p_token text)
returns text language plpgsql security definer set search_path = ''
as $$
declare v_role text;
begin
 if auth.uid() is null then raise exception 'Device pairing requires a signed-in session'; end if;
 if p_token is null or length(p_token)<32 or length(p_token)>128 then raise exception 'Invalid or expired QR code'; end if;
 select staff_role into v_role from public.staff_qr_tokens
 where token_hash=encode(extensions.digest(p_token,'sha256'),'hex') and expires_at>now()
 for update;
 if v_role is null then raise exception 'This QR code has expired or has already been used. Ask the administrator for a new one.'; end if;
 update public.profiles set role=v_role where id=auth.uid();
 delete from public.staff_qr_tokens where token_hash=encode(extensions.digest(p_token,'sha256'),'hex');
 return v_role;
end;
$$;
revoke all on function public.claim_staff_qr_token(text) from public;
grant execute on function public.claim_staff_qr_token(text) to authenticated;

create or replace function public.kitchen_mark_order_ready(p_order_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_role text;
begin
 select role into v_role from public.profiles where id=auth.uid();
 if coalesce(v_role,'') not in ('admin','kitchen') then raise exception 'Kitchen access required'; end if;
 update public.orders set status='ready' where id=p_order_id and status in ('new','preparing');
 if not found then raise exception 'Order is no longer waiting for preparation'; end if;
end;
$$;
revoke all on function public.kitchen_mark_order_ready(uuid) from public, anon;
grant execute on function public.kitchen_mark_order_ready(uuid) to authenticated;
