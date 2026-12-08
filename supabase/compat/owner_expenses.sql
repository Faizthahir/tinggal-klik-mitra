-- Add this after backend/supabase/migrations/003_sync_security.sql and
-- 004_two_apps_roles.sql in the SAME Supabase project used by both apps.
-- This is additive: it does not modify the backend's existing tables.

create table if not exists public.owner_expenses (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.kos_listings(id) on delete cascade,
  description text not null,
  amount bigint not null check (amount > 0),
  spent_on date not null default current_date,
  created_at timestamptz not null default now()
);

create index if not exists owner_expenses_listing_spent_on_idx
  on public.owner_expenses (listing_id, spent_on desc);

alter table public.owner_expenses enable row level security;
grant select, insert, update, delete on public.owner_expenses to authenticated;

drop policy if exists owner_expenses_owner_all on public.owner_expenses;
create policy owner_expenses_owner_all
  on public.owner_expenses
  for all
  to authenticated
  using (public.can_manage_listing(listing_id))
  with check (public.can_manage_listing(listing_id));
