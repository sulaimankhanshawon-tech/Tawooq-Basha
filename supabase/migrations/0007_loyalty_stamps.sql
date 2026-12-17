-- Tawook Basha loyalty stamps: award once per paid + completed order.
create or replace function public.normalize_loyalty_phone(p_phone text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare v text;
begin
  v := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  if v like '00966%' then
    v := substring(v from 3);
  elsif v like '966%' then
    null;
  elsif v like '05%' then
    v := '966' || substring(v from 2);
  elsif v like '5%' then
    v := '966' || v;
  end if;
  return nullif(v, '');
end;
$$;

create table if not exists public.loyalty_settings (
  id integer primary key default 1 check (id = 1),
  is_enabled boolean not null default true,
  first_order_stamps integer not null default 3 check (first_order_stamps between 1 and 12),
  regular_order_stamps integer not null default 1 check (regular_order_stamps between 1 and 12),
  stamps_required integer not null default 12 check (stamps_required between 2 and 12),
  reward_title text not null default 'Your Tawook Basha reward',
  updated_at timestamptz not null default now()
);
insert into public.loyalty_settings(id) values (1) on conflict (id) do nothing;

create table if not exists public.loyalty_cards (
  phone text primary key,
  customer_name text,
  lifetime_eligible_orders integer not null default 0,
  current_stamps integer not null default 0 check (current_stamps between 0 and 11),
  cycle_number integer not null default 1,
  updated_at timestamptz not null default now()
);

create table if not exists public.loyalty_stamp_events (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  order_no bigint not null,
  phone text not null references public.loyalty_cards(phone) on delete cascade,
  cycle_number integer not null,
  stamps_awarded integer not null check (stamps_awarded between 1 and 12),
  earned_at timestamptz not null default now()
);
create index if not exists loyalty_stamp_events_phone_date_idx
  on public.loyalty_stamp_events(phone, earned_at desc);

create table if not exists public.loyalty_rewards (
  id uuid primary key default gen_random_uuid(),
  phone text not null references public.loyalty_cards(phone) on delete cascade,
  cycle_number integer not null,
  reward_title text not null,
  unlocked_at timestamptz not null default now(),
  redeemed_at timestamptz,
  redeemed_by uuid references auth.users(id),
  unique(phone, cycle_number)
);
create index if not exists loyalty_rewards_phone_date_idx
  on public.loyalty_rewards(phone, unlocked_at desc);

alter table public.loyalty_settings enable row level security;
alter table public.loyalty_cards enable row level security;
alter table public.loyalty_stamp_events enable row level security;
alter table public.loyalty_rewards enable row level security;

drop policy if exists "admin manage loyalty settings" on public.loyalty_settings;
create policy "admin manage loyalty settings" on public.loyalty_settings
for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "staff read loyalty settings" on public.loyalty_settings;
create policy "staff read loyalty settings" on public.loyalty_settings
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','cashier'))
);

drop policy if exists "staff read loyalty cards" on public.loyalty_cards;
create policy "staff read loyalty cards" on public.loyalty_cards
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','cashier'))
);

drop policy if exists "staff read loyalty stamp events" on public.loyalty_stamp_events;
create policy "staff read loyalty stamp events" on public.loyalty_stamp_events
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','cashier'))
);

drop policy if exists "staff read loyalty rewards" on public.loyalty_rewards;
create policy "staff read loyalty rewards" on public.loyalty_rewards
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('admin','cashier'))
);

create or replace function public.award_loyalty_stamp_for_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$$
declare
  v_phone text;
  v_card public.loyalty_cards%rowtype;
  v_settings public.loyalty_settings%rowtype;
  v_award integer;
  v_cycle integer;
begin
  if new.status <> 'completed' or new.payment_status <> 'paid' then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    if old.status = 'completed' and old.payment_status = 'paid' then
      return new;
    end if;
  end if;

  v_phone := public.normalize_loyalty_phone(new.customer_phone);
  if v_phone is null or length(v_phone) < 7 then
    return new;
  end if;

  select * into v_settings from public.loyalty_settings where id = 1;
  if not found or not v_settings.is_enabled then
    return new;
  end if;

  insert into public.loyalty_cards(phone, customer_name)
  values(v_phone, nullif(left(trim(coalesce(new.customer_name,'')),100),''))
  on conflict(phone) do nothing;

  select * into v_card from public.loyalty_cards where phone = v_phone for update;
  if exists(select 1 from public.loyalty_stamp_events where order_id = new.id) then
    return new;
  end if;

  v_award := case when v_card.lifetime_eligible_orders = 0
    then v_settings.first_order_stamps else v_settings.regular_order_stamps end;
  v_cycle := v_card.cycle_number;

  insert into public.loyalty_stamp_events(order_id, order_no, phone, cycle_number, stamps_awarded)
  values(new.id, new.order_no, v_phone, v_cycle, v_award);

  if v_card.current_stamps + v_award >= v_settings.stamps_required then
    insert into public.loyalty_rewards(phone, cycle_number, reward_title)
    values(v_phone, v_cycle, v_settings.reward_title)
    on conflict(phone, cycle_number) do nothing;

    update public.loyalty_cards
    set customer_name = coalesce(nullif(left(trim(coalesce(new.customer_name,'')),100),''), customer_name),
        lifetime_eligible_orders = lifetime_eligible_orders + 1,
        current_stamps = v_card.current_stamps + v_award - v_settings.stamps_required,
        cycle_number = cycle_number + 1,
        updated_at = now()
    where phone = v_phone;
  else
    update public.loyalty_cards
    set customer_name = coalesce(nullif(left(trim(coalesce(new.customer_name,'')),100),''), customer_name),
        lifetime_eligible_orders = lifetime_eligible_orders + 1,
        current_stamps = v_card.current_stamps + v_award,
        updated_at = now()
    where phone = v_phone;
  end if;
  return new;
end;
$$;

drop trigger if exists orders_award_loyalty_stamp on public.orders;
create trigger orders_award_loyalty_stamp
after insert or update on public.orders
for each row execute function public.award_loyalty_stamp_for_order();

create or replace function public.get_public_loyalty_card(p_phone text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$$
declare
  v_phone text;
  v_card public.loyalty_cards%rowtype;
  v_settings public.loyalty_settings%rowtype;
  v_result jsonb;
begin
  v_phone := public.normalize_loyalty_phone(p_phone);
  if v_phone is null or length(v_phone) < 7 or length(v_phone) > 15 then
    raise exception 'Enter a valid mobile number';
  end if;
  select * into v_settings from public.loyalty_settings where id = 1;
  if not found or not v_settings.is_enabled then
    return jsonb_build_object('enabled', false);
  end if;
  select * into v_card from public.loyalty_cards where phone = v_phone;
  if not found then
    return jsonb_build_object(
      'enabled', true, 'found', false,
      'restaurant', 'TAWOOK BASHA',
      'stamps_required', v_settings.stamps_required,
      'current_stamps', 0, 'cycle_number', 1,
      'first_order_stamps', v_settings.first_order_stamps,
      'regular_order_stamps', v_settings.regular_order_stamps
    );
  end if;
  select jsonb_build_object(
    'enabled', true,
    'found', true,
    'restaurant', 'TAWOOK BASHA',
    'customer_name', v_card.customer_name,
    'current_stamps', v_card.current_stamps,
    'stamps_required', v_settings.stamps_required,
    'cycle_number', v_card.cycle_number,
    'lifetime_eligible_orders', v_card.lifetime_eligible_orders,
    'stamp_history', coalesce((
      select jsonb_agg(jsonb_build_object(
        'order_no', e.order_no, 'stamps_awarded', e.stamps_awarded,
        'cycle_number', e.cycle_number, 'earned_at', e.earned_at
      ) order by e.earned_at desc)
      from (
        select * from public.loyalty_stamp_events
        where phone = v_phone order by earned_at desc limit 24
      ) e
    ), '[]'::jsonb),
    'rewards', coalesce((
      select jsonb_agg(jsonb_build_object(
        'reward_title', r.reward_title, 'cycle_number', r.cycle_number,
        'unlocked_at', r.unlocked_at, 'redeemed_at', r.redeemed_at
      ) order by r.unlocked_at desc)
      from (
        select * from public.loyalty_rewards
        where phone = v_phone order by unlocked_at desc limit 12
      ) r
    ), '[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.get_public_loyalty_card(text) from public;
grant execute on function public.get_public_loyalty_card(text) to anon, authenticated;

create or replace function public.redeem_loyalty_reward(p_reward_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$$
declare v_role text;
begin
  select role into v_role from public.profiles where id = auth.uid();
  if coalesce(v_role, '') not in ('admin','cashier') then
    raise exception 'Cashier or admin access required';
  end if;
  update public.loyalty_rewards
  set redeemed_at = now(), redeemed_by = auth.uid()
  where id = p_reward_id and redeemed_at is null;
  if not found then
    raise exception 'Reward is already redeemed or unavailable';
  end if;
end;
$$;
revoke all on function public.redeem_loyalty_reward(uuid) from public, anon;
grant execute on function public.redeem_loyalty_reward(uuid) to authenticated;
