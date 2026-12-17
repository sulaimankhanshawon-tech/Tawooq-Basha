-- Live table presence for the ten customer table QR codes.
create table if not exists public.table_presence (
  table_number integer primary key check (table_number between 1 and 10),
  last_seen timestamptz not null default now()
);
alter table public.table_presence enable row level security;
drop policy if exists "admin and cashier view table presence" on public.table_presence;
create policy "admin and cashier view table presence"
on public.table_presence for select to authenticated
using (exists (
  select 1 from public.profiles p
  where p.id = auth.uid() and p.role in ('admin','cashier')
));

create or replace function public.touch_table_presence(p_table_number integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_table_number < 1 or p_table_number > 10 then
    raise exception 'Invalid table number';
  end if;
  insert into public.table_presence(table_number,last_seen)
  values(p_table_number,now())
  on conflict(table_number) do update set last_seen=excluded.last_seen;
end;
$$;
revoke all on function public.touch_table_presence(integer) from public;
grant execute on function public.touch_table_presence(integer) to anon, authenticated;

create or replace function public.clear_table_presence_after_payment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.order_type = 'dine_in'
     and new.payment_status = 'paid'
     and old.payment_status is distinct from new.payment_status
     and not exists (
       select 1 from public.orders o
       where o.order_type='dine_in'
         and o.table_number=new.table_number
         and o.payment_status='unpaid'
         and o.status <> 'cancelled'
         and o.id <> new.id
     ) then
    delete from public.table_presence where table_number=new.table_number;
  end if;
  return new;
end;
$$;
drop trigger if exists clear_table_presence_after_payment on public.orders;
create trigger clear_table_presence_after_payment
after update of payment_status on public.orders
for each row execute function public.clear_table_presence_after_payment();

do $$
begin
  alter publication supabase_realtime add table public.table_presence;
exception when duplicate_object then null;
end $$;
