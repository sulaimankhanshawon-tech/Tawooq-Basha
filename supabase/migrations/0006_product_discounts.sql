-- Product-specific menu discounts with scheduled and open-ended durations.
alter table public.offers
  add column if not exists product_id uuid references public.products(id) on delete cascade,
  add column if not exists discount_type text,
  add column if not exists discount_value numeric(10,2),
  add column if not exists starts_at timestamptz not null default now();

alter table public.offers alter column expires_at drop not null;

alter table public.offers drop constraint if exists offers_discount_type_check;
alter table public.offers add constraint offers_discount_type_check
  check (discount_type is null or discount_type in ('percentage','fixed'));

alter table public.offers drop constraint if exists offers_discount_value_check;
alter table public.offers add constraint offers_discount_value_check
  check (discount_value is null or discount_value > 0);

alter table public.offers drop constraint if exists offers_product_discount_pair_check;
alter table public.offers add constraint offers_product_discount_pair_check
  check (
    (product_id is null and discount_type is null and discount_value is null)
    or
    (product_id is not null and discount_type is not null and discount_value is not null)
  );

create index if not exists offers_active_product_window_idx
  on public.offers(product_id, starts_at, expires_at)
  where is_active = true;

drop policy if exists "public read active offers" on public.offers;
create policy "public read active offers" on public.offers
for select to anon, authenticated
using (
  (
    is_active = true
    and starts_at <= now()
    and (expires_at is null or expires_at > now())
  )
  or public.is_admin()
);

-- Apply the active item discount on the server, never trusting a browser-supplied price.
create or replace function public.create_customer_order(
 p_order_type text, p_table_number int, p_customer_name text, p_customer_phone text, p_notes text, p_items jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
 v_order_id uuid; v_order_no bigint; v_total numeric(10,2):=0; v_item jsonb;
 v_product public.products%rowtype; v_qty int; v_line numeric(10,2);
 v_discount public.offers%rowtype; v_unit_price numeric(10,2);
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
   v_unit_price:=v_product.price;
   select * into v_discount
   from public.offers
   where product_id=v_product.id
     and is_active=true
     and starts_at<=now()
     and (expires_at is null or expires_at>now())
     and discount_type is not null
   order by starts_at desc, created_at desc
   limit 1;
   if found then
     if v_discount.discount_type='percentage' then
       v_unit_price:=greatest(0,round(v_product.price*(1-least(v_discount.discount_value,100)/100),2));
     elsif v_discount.discount_type='fixed' then
       v_unit_price:=greatest(0,round(v_product.price-least(v_discount.discount_value,v_product.price),2));
     end if;
   end if;
   v_line:=v_unit_price*v_qty; v_total:=v_total+v_line;
   insert into public.order_items(order_id,product_id,product_name,quantity,unit_price,line_total)
   values(v_order_id,v_product.id,v_product.name,v_qty,v_unit_price,v_line);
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
