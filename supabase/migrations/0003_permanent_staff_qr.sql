-- Permanent reusable staff QR credentials. Run after 0002_staff_qr_pairing.sql.
-- Keep only the latest credential for each staff role.
with ranked as (
  select id, row_number() over (partition by staff_role order by created_at desc, id desc) as rn
  from public.staff_qr_tokens
)
delete from public.staff_qr_tokens t using ranked r where t.id=r.id and r.rn>1;

alter table public.staff_qr_tokens alter column expires_at drop not null;
alter table public.staff_qr_tokens alter column expires_at drop default;
update public.staff_qr_tokens set expires_at = null;
create unique index if not exists staff_qr_tokens_one_per_role
  on public.staff_qr_tokens(staff_role);

create or replace function public.issue_staff_qr_token(p_role text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token text;
begin
  if not exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  ) then
    raise exception 'Only an administrator can create or reset staff QR codes';
  end if;
  if p_role not in ('cashier','kitchen') then
    raise exception 'Invalid staff role';
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.staff_qr_tokens(token_hash, staff_role, created_by, expires_at)
  values (
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    p_role,
    auth.uid(),
    null
  )
  on conflict (staff_role) do update
    set token_hash = excluded.token_hash,
        created_by = excluded.created_by,
        created_at = now(),
        expires_at = null;

  return v_token;
end;
$$;
revoke all on function public.issue_staff_qr_token(text) from public, anon;
grant execute on function public.issue_staff_qr_token(text) to authenticated;

create or replace function public.claim_staff_qr_token(p_token text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  if auth.uid() is null then
    raise exception 'Device pairing requires a signed-in session';
  end if;
  if p_token is null or length(p_token) < 32 or length(p_token) > 128 then
    raise exception 'Invalid staff QR code';
  end if;

  select staff_role into v_role
  from public.staff_qr_tokens
  where token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
    and expires_at is null;

  if v_role is null then
    raise exception 'This staff QR code is invalid or has been reset by the administrator';
  end if;

  update public.profiles set role = v_role where id = auth.uid();
  if not found then
    raise exception 'Staff profile could not be initialized. Please scan again';
  end if;

  -- Deliberately retain the hashed credential: the same QR can pair other devices.
  return v_role;
end;
$$;
revoke all on function public.claim_staff_qr_token(text) from public;
grant execute on function public.claim_staff_qr_token(text) to authenticated;
