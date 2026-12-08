-- Jalankan di Supabase SQL Editor pada project yang sama dengan aplikasi Kos.
-- Menambahkan harga harian dan komponen tagihan yang dipakai aplikasi Mitra.

alter table public.kos_rooms
  add column if not exists daily_price integer;

alter table public.invoices
  add column if not exists late_fee integer not null default 0,
  add column if not exists paid_amount integer not null default 0;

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

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'kos_rooms_daily_price_nonnegative'
      and conrelid = 'public.kos_rooms'::regclass
  ) then
    alter table public.kos_rooms
      add constraint kos_rooms_daily_price_nonnegative
      check (daily_price is null or daily_price >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'invoices_late_fee_nonnegative'
      and conrelid = 'public.invoices'::regclass
  ) then
    alter table public.invoices
      add constraint invoices_late_fee_nonnegative check (late_fee >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'invoices_paid_amount_range'
      and conrelid = 'public.invoices'::regclass
  ) then
    alter table public.invoices
      add constraint invoices_paid_amount_range
      check (paid_amount >= 0 and paid_amount <= amount);
  end if;
end $$;

-- Invoice biasanya dibuat otomatis ketika booking diterima (migration 003).
-- Fungsi ini menangani booking lama yang belum memiliki invoice dan tetap
-- memastikan booking tersebut milik mitra yang sedang login.
create or replace function public.create_owner_invoice(
  p_booking_id uuid,
  p_due_at timestamptz
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  created_invoice_id uuid;
begin
  if auth.uid() is null or public.current_app_role() <> 'kos_owner' then
    raise exception 'Hanya akun mitra yang dapat membuat tagihan.';
  end if;

  insert into public.invoices (
    booking_id, customer_id, listing_name, amount, due_at, status, late_fee, paid_amount
  )
  select b.id, b.customer_id, l.name, l.monthly_price, p_due_at,
         'unpaid', 0, 0
  from public.bookings b
  join public.kos_listings l on l.id = b.listing_id
  where b.id = p_booking_id
    and b.kind = 'booking'
    and b.status = 'accepted'
    and l.owner_id = auth.uid()
  on conflict (booking_id) do nothing
  returning id into created_invoice_id;

  if created_invoice_id is null then
    raise exception 'Booking tidak ditemukan, belum diterima, atau sudah memiliki tagihan.';
  end if;

  return created_invoice_id;
end;
$$;

grant execute on function public.create_owner_invoice(uuid, timestamptz)
  to authenticated;
