-- Apply once in the EXISTING Tinggal Klik Kos project's SQL Editor.
-- Expected shared profile columns: id, email, display_name, role.
-- This creates a profile from Auth metadata and never trusts client-supplied admin roles.

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_role text := coalesce(
    new.raw_user_meta_data ->> 'requested_role',
    new.raw_user_meta_data ->> 'role',
    'customer'
  );
  saved_role text;
begin
  saved_role := case
    when requested_role in ('owner', 'kos_owner') then 'kos_owner'
    else 'customer'
  end;

  insert into public.profiles (id, email, display_name, role)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      split_part(coalesce(new.email, ''), '@', 1)
    ),
    saved_role
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_auth_user();

revoke all on function public.handle_new_auth_user() from public, anon, authenticated;

-- Verify after applying:
-- select u.id, u.email, p.display_name, p.role
-- from auth.users u left join public.profiles p on p.id = u.id
-- order by u.created_at desc;

-- If the account already exists in Auth but has no profile row, backfill only
-- that account after replacing the UUID with its Auth UID:
-- insert into public.profiles (id, email, display_name, role)
-- select u.id, coalesce(u.email, ''),
--        coalesce(nullif(trim(u.raw_user_meta_data ->> 'display_name'), ''),
--                 split_part(coalesce(u.email, ''), '@', 1)),
--        'kos_owner'
-- from auth.users u
-- where u.id = 'REPLACE_WITH_AUTH_UID'
-- on conflict (id) do update
-- set email = excluded.email,
--     display_name = excluded.display_name,
--     role = 'kos_owner';
