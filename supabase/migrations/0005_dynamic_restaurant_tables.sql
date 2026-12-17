-- Dynamic restaurant tables: start with four, allow admins to expand later.
create table if not exists public.restaurant_tables (
  table_number integer primary key check (table_number between 1 and 500),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

insert into public.restaurant_tables(table_number,is_active)
values (1,true),(2,true),(3,true),(4,true)
on conflict (table_number) do update set is_active=true;

alter table public.table_presence drop constraint if exists table_presence_table_number_check;
alter table public.table_presence add constraint table_presence_table_number_check check (table_number between 1 and 500);

drop policy if exists "admin clear table presence" on public.table_presence;
create policy "admin clear table presence"
on public.table_presence for delete to authenticated
using (public.is_admin());

alter table public.restaurant_tables enable row level security;
drop policy if exists "admin and cashier view restaurant tables" on public.restaurant_tables;
create policy "admin and cashier view restaurant tables"
on public.restaurant_tables for select to authenticated
using (exists (
  select 1 from public.profiles p
  where p.id=auth.uid() and p.role in ('admin','cashier')
));
drop policy if exists "admin manage restaurant tables" on public.restaurant_tables;
create policy "admin manage restaurant tables"
on public.restaurant_tables for all to authenticated
using (public.is_admin()) with check (public.is_admin());

create or replace function public.touch_table_presence(p_table_number integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.restaurant_tables
    where table_number=p_table_number and is_active=true
  ) then
    raise exception 'This table is not currently available';
  end if;
  insert into public.table_presence(table_number,last_seen)
  values(p_table_number,now())
  on conflict(table_number) do update set last_seen=excluded.last_seen;
end;
$$;
revoke all on function public.touch_table_presence(integer) from public;
grant execute on function public.touch_table_presence(integer) to anon, authenticated;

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
 if p_order_type='dine_in' and not exists (
   select 1 from public.restaurant_tables
   where table_number=p_table_number and is_active=true
 ) then raise exception 'This table is not currently available'; end if;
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

do $ begin
  alter publication supabase_realtime add table public.restaurant_tables;
exception when duplicate_object then null;
end $;
