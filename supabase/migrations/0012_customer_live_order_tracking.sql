-- Secure customer order tracking using an unguessable per-order token.
alter table public.orders
  add column if not exists tracking_token uuid not null default gen_random_uuid();

create or replace function public.create_customer_order(
 p_order_type text, p_table_number int, p_customer_name text, p_customer_phone text, p_notes text, p_items jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
 v_order_id uuid; v_order_no bigint; v_tracking_token uuid;
 v_total numeric(10,2):=0; v_item jsonb; v_product public.products%rowtype;
 v_qty int; v_line numeric(10,2); v_discount public.offers%rowtype;
 v_unit_price numeric(10,2); v_normalized_phone text;
begin
 if p_order_type not in ('dine_in','pickup') then raise exception 'Invalid order type'; end if;
 v_normalized_phone := public.normalize_loyalty_phone(p_customer_phone);
 if v_normalized_phone is null or length(v_normalized_phone)<9 or length(v_normalized_phone)>15 then
   raise exception 'A valid mobile number is required for your order and loyalty card';
 end if;
 if p_order_type='dine_in' and not exists (
   select 1 from public.restaurant_tables where table_number=p_table_number and is_active=true
 ) then raise exception 'This table is not currently available'; end if;
 if p_order_type='pickup' then p_table_number:=null; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then raise exception 'Invalid cart'; end if;
 insert into public.orders(order_type,table_number,customer_name,customer_phone,notes)
 values(p_order_type,p_table_number,nullif(left(trim(coalesce(p_customer_name,'')),100),''),nullif(left(trim(coalesce(p_customer_phone,'')),30),''),nullif(left(trim(coalesce(p_notes,'')),500),''))
 returning id,order_no,tracking_token into v_order_id,v_order_no,v_tracking_token;
 for v_item in select value from jsonb_array_elements(p_items) loop
   v_qty:=(v_item->>'quantity')::int;
   if v_qty<1 or v_qty>20 then raise exception 'Invalid quantity'; end if;
   select * into v_product from public.products where id=(v_item->>'product_id')::uuid and is_available=true;
   if not found then raise exception 'A selected item is no longer available'; end if;
   v_unit_price:=v_product.price;
   select * into v_discount from public.offers
   where product_id=v_product.id and is_active=true and starts_at<=now()
     and (expires_at is null or expires_at>now()) and discount_type is not null
   order by starts_at desc,created_at desc limit 1;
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
 return jsonb_build_object('order_id',v_order_id,'order_no',v_order_no,'tracking_token',v_tracking_token);
exception when others then
 if v_order_id is not null then delete from public.orders where id=v_order_id; end if;
 raise;
end;
$$;
revoke all on function public.create_customer_order(text,int,text,text,text,jsonb) from public;
grant execute on function public.create_customer_order(text,int,text,text,text,jsonb) to anon,authenticated;

create or replace function public.get_public_order_tracking(p_order_id uuid,p_tracking_token uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
 select jsonb_build_object(
   'order_id',o.id,'order_no',o.order_no,'order_type',o.order_type,
   'table_number',o.table_number,'customer_name',o.customer_name,
   'status',o.status,'payment_status',o.payment_status,'total',o.total,
   'created_at',o.created_at,
   'items',coalesce((select jsonb_agg(jsonb_build_object(
     'product_name',i.product_name,'quantity',i.quantity,
     'unit_price',i.unit_price,'line_total',i.line_total
   ) order by i.id) from public.order_items i where i.order_id=o.id),'[]'::jsonb)
 )
 from public.orders o
 where o.id=p_order_id and o.tracking_token=p_tracking_token
   and o.status<>'cancelled'
 limit 1;
$$;
revoke all on function public.get_public_order_tracking(uuid,uuid) from public;
grant execute on function public.get_public_order_tracking(uuid,uuid) to anon,authenticated;
