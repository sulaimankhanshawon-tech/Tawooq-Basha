-- Require a valid customer phone number for every public order.
-- The same normalized number is used by the loyalty stamp trigger.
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
 if public.normalize_loyalty_phone(p_customer_phone) is null or length(public.normalize_loyalty_phone(p_customer_phone)) < 9 or length(public.normalize_loyalty_phone(p_customer_phone)) > 15 then raise exception 'A valid mobile number is required for your order and loyalty card'; end if;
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
