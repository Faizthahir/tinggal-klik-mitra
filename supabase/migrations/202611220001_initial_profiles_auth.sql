-- Shared initial auth/profile layer for Tinggal Klik Kos and Tinggal Klik Mitra.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  full_name text not null default '',
  role text not null default 'user' check (role in ('user', 'owner', 'admin')),
  is_super_admin boolean not null default false,
  is_blocked boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end; $$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare requested_role text;
begin
  requested_role := coalesce(new.raw_user_meta_data ->> 'role', 'user');
  if requested_role not in ('user', 'owner') then
    raise exception 'Role pendaftaran tidak valid';
  end if;
  insert into public.profiles (id, email, full_name, role)
  values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data ->> 'full_name', ''), requested_role);
  return new;
end; $$;

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin' and not p.is_blocked)
$$;
create or replace function public.is_owner()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'owner' and not p.is_blocked)
$$;
create or replace function public.is_property_owner(property_id uuid)
returns boolean language plpgsql stable security definer set search_path = '' as $$
declare owns_property boolean := false;
begin
  -- The shared properties table is introduced by the next schema migration.
  if to_regclass('public.properties') is not null then
    execute 'select exists (select 1 from public.properties where id = $1 and owner_id = $2)'
      into owns_property using property_id, auth.uid();
  end if;
  return owns_property;
end;
$$;

alter table public.profiles enable row level security;
grant select on public.profiles to authenticated;
grant update (full_name) on public.profiles to authenticated;

-- A user may read their own profile; admins may read profiles for moderation.
drop policy if exists "profiles_select_self_or_admin" on public.profiles;
create policy "profiles_select_self_or_admin" on public.profiles for select to authenticated
using (id = auth.uid() or public.is_admin());
-- A user may update only their own non-privileged profile fields.
drop policy if exists "profiles_update_self" on public.profiles;
create policy "profiles_update_self" on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());
-- Account creation is exclusively through the auth trigger.
revoke insert, delete on public.profiles from anon, authenticated;
revoke update (role, is_super_admin, is_blocked) on public.profiles from authenticated;

-- Create initial admins manually with SQL after account creation; never from client metadata.
comment on column public.profiles.role is 'Role aplikasi; perubahan role hanya melalui prosedur administrasi tepercaya.';
