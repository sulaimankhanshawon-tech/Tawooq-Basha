-- Tawook Basha QR ordering schema. Run once in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'staff' check (role in ('staff','admin')),
  created_at timestamptz not null default now()
);
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles(id,email,role) values(new.id,new.email,'staff')
  on conflict(id) do update set email=excluded.email;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = ''
as $$ select exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='admin'); $$;

create table if not exists public.categories (
 id uuid primary key default gen_random_uuid(), name text not null unique,
 sort_order int not null default 0, created_at timestamptz not null default now()
);
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(), category_id uuid references public.categories(id) on delete set null,
 name text not null, description text, price numeric(10,2) not null check(price>0),
 image_url text, is_available boolean not null default true, created_at timestamptz not null default now()
);
create table if not exists public.offers (
 id uuid primary key default gen_random_uuid(), title text not null, description text,
 discount_label text, expires_at timestamptz not null, is_active boolean not null default true,
 created_at timestamptz not null default now()
);
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), order_no bigint generated always as identity unique,
 order_type text not null check(order_type in ('dine_in','pickup')),
 table_number int check(table_number between 1 and 500),
 customer_name text, customer_phone text, notes text,
 status text not null default 'new' check(status in ('new','preparing','ready','completed','cancelled')),
 payment_status text not null default 'unpaid' check(payment_status in ('unpaid','paid')),
 total numeric(10,2) not null default 0 check(total>=0),
 created_at timestamptz not null default now(),
 constraint dine_in_requires_table check((order_type='dine_in' and table_number is not null) or (order_type='pickup' and table_number is null))
);
create table if not exists public.order_items (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade,
 product_id uuid references public.products(id) on delete set null, product_name text not null,
 quantity int not null check(quantity between 1 and 20), unit_price numeric(10,2) not null,
 line_total numeric(10,2) not null
);

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.offers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "profile self or admin read" on public.profiles;
create policy "profile self or admin read" on public.profiles for select to authenticated using(id=auth.uid() or public.is_admin());
drop policy if exists "admin manage profiles" on public.profiles;
create policy "admin manage profiles" on public.profiles for all to authenticated using(public.is_admin()) with check(public.is_admin());

drop policy if exists "public read categories" on public.categories;
create policy "public read categories" on public.categories for select to anon,authenticated using(true);
drop policy if exists "admin manage categories" on public.categories;
create policy "admin manage categories" on public.categories for all to authenticated using(public.is_admin()) with check(public.is_admin());

drop policy if exists "public read available products" on public.products;
create policy "public read available products" on public.products for select to anon,authenticated using(is_available or public.is_admin());
drop policy if exists "admin manage products" on public.products;
create policy "admin manage products" on public.products for all to authenticated using(public.is_admin()) with check(public.is_admin());

drop policy if exists "public read active offers" on public.offers;
create policy "public read active offers" on public.offers for select to anon,authenticated using(is_active and expires_at>now() or public.is_admin());
drop policy if exists "admin manage offers" on public.offers;
create policy "admin manage offers" on public.offers for all to authenticated using(public.is_admin()) with check(public.is_admin());

drop policy if exists "admin read orders" on public.orders;
create policy "admin read orders" on public.orders for select to authenticated using(public.is_admin());
drop policy if exists "admin update orders" on public.orders;
create policy "admin update orders" on public.orders for update to authenticated using(public.is_admin()) with check(public.is_admin());
drop policy if exists "admin read order items" on public.order_items;
create policy "admin read order items" on public.order_items for select to authenticated using(public.is_admin());

-- Customers call this function; prices and totals are always calculated from the database.
create or replace function public.create_customer_order(
 p_order_type text, p_table_number int, p_customer_name text, p_customer_phone text, p_notes text, p_items jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
 v_order_id uuid; v_order_no bigint; v_total numeric(10,2):=0; v_item jsonb;
 v_product public.products%rowtype; v_qty int; v_line numeric(10,2);
begin
 if p_order_type not in ('dine_in','pickup') then raise exception 'Invalid order type'; end if;
 if p_order_type='dine_in' and (p_table_number is null or p_table_number<1 or p_table_number>500) then raise exception 'Invalid table'; end if;
 if p_order_type='pickup' then p_table_number:=null; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then raise exception 'Invalid cart'; end if;
 insert into public.orders(order_type,table_number,customer_name,customer_phone,notes)
 values(p_order_type,p_table_number,nullif(left(trim(coalesce(p_customer_name,'')),100),''),nullif(left(trim(coalesce(p_customer_phone,'')),30),''),nullif(left(trim(coalesce(p_notes,'')),500),''))
 returning id,order_no into v_order_id,v_order_no;
 for v_item in select value from jsonb_array_elements(p_items) loop
   v_qty:=(v_item->>'quantity')::int;
   if v_qty<1 or v_qty>20 then raise exception 'Invalid quantity'; end if;
   select * into v_product from public.products where id=(v_item->>'product_id')::uuid and is_available=true;
   if not found then raise exception 'A selected item is no longer available'; end if;
   v_line:=v_product.price*v_qty; v_total:=v_total+v_line;
   insert into public.order_items(order_id,product_id,product_name,quantity,unit_price,line_total)
   values(v_order_id,v_product.id,v_product.name,v_qty,v_product.price,v_line);
 end loop;
 update public.orders set total=v_total where id=v_order_id;
 return jsonb_build_object('order_id',v_order_id,'order_no',v_order_no);
exception when others then
 if v_order_id is not null then delete from public.orders where id=v_order_id; end if;
 raise;
end;
$$;
revoke all on function public.create_customer_order(text,int,text,text,text,jsonb) from public;
grant execute on function public.create_customer_order(text,int,text,text,text,jsonb) to anon,authenticated;

-- Realtime cashier feed.
do $$ begin
  alter publication supabase_realtime add table public.orders;
exception when duplicate_object then null;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.order_items;
exception when duplicate_object then null;
end $$;

-- Optional public image bucket; uploads remain restricted to admins.
insert into storage.buckets(id,name,public) values('menu-images','menu-images',true) on conflict(id) do nothing;
drop policy if exists "public view menu images" on storage.objects;
create policy "public view menu images" on storage.objects for select using(bucket_id='menu-images');
drop policy if exists "admin upload menu images" on storage.objects;
create policy "admin upload menu images" on storage.objects for insert to authenticated with check(bucket_id='menu-images' and public.is_admin());
drop policy if exists "admin update menu images" on storage.objects;
create policy "admin update menu images" on storage.objects for update to authenticated using(bucket_id='menu-images' and public.is_admin()) with check(bucket_id='menu-images' and public.is_admin());


-- Kitchen staff can see incoming orders and mark an order ready for service.
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('staff','admin','kitchen'));

drop policy if exists "kitchen read orders" on public.orders;
create policy "kitchen read orders" on public.orders
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','kitchen'))
);
drop policy if exists "kitchen read order items" on public.order_items;
create policy "kitchen read order items" on public.order_items
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','kitchen'))
);

create or replace function public.kitchen_mark_order_ready(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_role text;
begin
  select role into v_role from public.profiles where id=auth.uid();
  if coalesce(v_role,'') not in ('admin','kitchen') then
    raise exception 'Kitchen access required';
  end if;
  update public.orders
  set status='ready'
  where id=p_order_id and status in ('new','preparing');
  if not found then
    raise exception 'Order is no longer waiting for preparation';
  end if;
end;
$$;
revoke all on function public.kitchen_mark_order_ready(uuid) from public, anon;
grant execute on function public.kitchen_mark_order_ready(uuid) to authenticated;
