-- Additive schema patch for the current Mitra backend shown in the latest
-- schema snapshot (profiles, kos_listings, kos_rooms, bookings, invoices, etc.).
-- Run this file in Supabase SQL Editor. It does not create the separate
-- marketplace schema (properties/rooms/payments) from the older migration set.

begin;

create extension if not exists pgcrypto;

-- Fields read or written by the owner screens and room-to-booking flow.
alter table public.kos_rooms
  add column if not exists room_type text not null default 'standard',
  add column if not exists size_sqm numeric(7,2),
  add column if not exists facilities text[] not null default '{}';

alter table public.kos_listings
  add column if not exists moderation_note text;

alter table public.bookings
  add column if not exists room_id uuid
    references public.kos_rooms(id) on delete set null,
  add column if not exists move_out date;

-- Older compatibility SQL added a stricter paid_amount <= amount check.
-- The Mitra screens record the settled total including any late fee.
alter table public.invoices
  drop constraint if exists invoices_paid_amount_range;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'kos_rooms_size_sqm_positive'
      and conrelid = 'public.kos_rooms'::regclass
  ) then
    alter table public.kos_rooms add constraint kos_rooms_size_sqm_positive
      check (size_sqm is null or size_sqm > 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'invoices_paid_amount_with_late_fee'
      and conrelid = 'public.invoices'::regclass
  ) then
    alter table public.invoices add constraint invoices_paid_amount_with_late_fee
      check (paid_amount >= 0 and paid_amount <= amount + late_fee);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'invoices_late_fee_nonnegative'
      and conrelid = 'public.invoices'::regclass
  ) then
    alter table public.invoices add constraint invoices_late_fee_nonnegative
      check (late_fee >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_move_out_after_move_in'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings add constraint bookings_move_out_after_move_in
      check (move_out is null or move_out >= move_in);
  end if;
end $$;

create index if not exists bookings_room_id_idx
  on public.bookings(room_id);
create index if not exists bookings_listing_move_out_idx
  on public.bookings(listing_id, move_out) where move_out is not null;
create index if not exists owner_expenses_listing_spent_on_idx
  on public.owner_expenses(listing_id, spent_on desc);

-- Tables used by the Mitra payment, bank-account, and verification screens.
create table if not exists public.owner_payment_accounts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  bank_name text not null,
  account_name text not null,
  account_number text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.owner_payment_submissions (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  payer_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  amount bigint not null check (amount > 0),
  method text not null default 'transfer',
  proof_path text not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  rejection_reason text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id)
);

create index if not exists owner_payment_submissions_owner_status_idx
  on public.owner_payment_submissions(owner_id, status, submitted_at desc);
create index if not exists owner_payment_submissions_invoice_idx
  on public.owner_payment_submissions(invoice_id, submitted_at desc);

create table if not exists public.owner_verifications (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  legal_name text,
  phone text,
  bank_name text,
  account_holder text,
  account_number text,
  ktp_object_path text,
  selfie_object_path text,
  status text not null default 'draft'
    check (status in ('draft', 'submitted', 'approved', 'rejected')),
  submitted_at timestamptz,
  review_note text,
  ktp_path text,
  selfie_path text,
  rejection_reason text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Helpers use this schema's role names and listing table. These replace
-- assumptions in older compatibility snippets about current_app_role helpers.
create or replace function public.current_app_role()
returns text
language sql stable security definer
set search_path = public
as $$
  select p.role from public.profiles p where p.id = auth.uid()
$$;

create or replace function public.can_manage_listing(p_listing_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.kos_listings l
    join public.profiles p on p.id = auth.uid()
    where l.id = p_listing_id
      and (l.owner_id = auth.uid() and p.role = 'kos_owner'
           or p.role = 'admin')
  )
$$;

revoke all on function public.current_app_role() from public, anon;
revoke all on function public.can_manage_listing(uuid) from public, anon;
grant execute on function public.current_app_role() to authenticated;
grant execute on function public.can_manage_listing(uuid) to authenticated;
grant execute on function public.current_app_role() to anon;
grant execute on function public.can_manage_listing(uuid) to anon;

-- Row-level security for the tables used by the current Mitra app.
alter table public.profiles enable row level security;
alter table public.kos_listings enable row level security;
alter table public.kos_rooms enable row level security;
alter table public.bookings enable row level security;
alter table public.chat_messages enable row level security;
alter table public.invoices enable row level security;
alter table public.favorites enable row level security;
alter table public.owner_expenses enable row level security;
alter table public.owner_payment_accounts enable row level security;
alter table public.owner_payment_submissions enable row level security;
alter table public.owner_verifications enable row level security;

grant select on public.profiles to authenticated;
revoke update on public.profiles from authenticated;
grant update(display_name) on public.profiles to authenticated;

drop policy if exists mitra_profiles_read_self_or_admin on public.profiles;
create policy mitra_profiles_read_self_or_admin on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists mitra_profiles_update_self_name on public.profiles;
create policy mitra_profiles_update_self_name on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

grant select on public.kos_listings to anon, authenticated;
grant insert, update on public.kos_listings to authenticated;
drop policy if exists mitra_listings_read on public.kos_listings;
create policy mitra_listings_read on public.kos_listings
  for select to anon, authenticated
  using (
    status = 'approved'
    or owner_id = auth.uid()
    or public.current_app_role() = 'admin'
  );
drop policy if exists mitra_owner_create_listing on public.kos_listings;
create policy mitra_owner_create_listing on public.kos_listings
  for insert to authenticated
  with check (
    owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
    and status = 'submitted'
  );
drop policy if exists mitra_owner_update_listing on public.kos_listings;
create policy mitra_owner_update_listing on public.kos_listings
  for update to authenticated
  using (owner_id = auth.uid() and public.current_app_role() = 'kos_owner')
  with check (
    owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
  );
drop policy if exists mitra_admin_manage_listings on public.kos_listings;
create policy mitra_admin_manage_listings on public.kos_listings
  for all to authenticated
  using (public.current_app_role() = 'admin')
  with check (public.current_app_role() = 'admin');

-- Owners may edit listing details after approval, but cannot change moderation
-- status or transfer listing ownership themselves.
create or replace function public.guard_mitra_listing_moderation()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  if public.current_app_role() is distinct from 'admin'
     and (new.status is distinct from old.status
          or new.owner_id is distinct from old.owner_id) then
    raise exception 'Hanya admin yang dapat mengubah status atau pemilik listing.';
  end if;
  return new;
end;
$$;
drop trigger if exists mitra_listing_moderation_guard on public.kos_listings;
create trigger mitra_listing_moderation_guard
  before update on public.kos_listings
  for each row execute function public.guard_mitra_listing_moderation();

grant select on public.kos_rooms to anon, authenticated;
grant insert, update, delete on public.kos_rooms to authenticated;
drop policy if exists mitra_rooms_read on public.kos_rooms;
create policy mitra_rooms_read on public.kos_rooms
  for select to anon, authenticated
  using (
    public.can_manage_listing(listing_id)
    or public.current_app_role() = 'admin'
    or exists (
      select 1 from public.kos_listings l
      where l.id = listing_id and l.status = 'approved'
    )
  );
drop policy if exists mitra_rooms_owner_manage on public.kos_rooms;
create policy mitra_rooms_owner_manage on public.kos_rooms
  for all to authenticated
  using (public.can_manage_listing(listing_id))
  with check (public.can_manage_listing(listing_id));

grant select, insert on public.bookings to authenticated;
grant update(status) on public.bookings to authenticated;
drop policy if exists mitra_bookings_read_participant on public.bookings;
create policy mitra_bookings_read_participant on public.bookings
  for select to authenticated
  using (
    customer_id = auth.uid()
    or public.can_manage_listing(listing_id)
    or public.current_app_role() = 'admin'
  );
drop policy if exists mitra_customer_create_booking on public.bookings;
create policy mitra_customer_create_booking on public.bookings
  for insert to authenticated
  with check (
    customer_id = auth.uid()
    and public.current_app_role() = 'customer'
    and status = 'pending'
    and exists (
      select 1 from public.kos_listings l
      where l.id = listing_id and l.status = 'approved'
    )
  );
drop policy if exists mitra_owner_respond_booking on public.bookings;
create policy mitra_owner_respond_booking on public.bookings
  for update to authenticated
  using (public.can_manage_listing(listing_id) and status = 'pending')
  with check (
    public.can_manage_listing(listing_id)
    and status in ('accepted', 'rejected')
  );

grant select, insert on public.chat_messages to authenticated;
drop policy if exists mitra_chat_read_participants on public.chat_messages;
create policy mitra_chat_read_participants on public.chat_messages
  for select to authenticated
  using (
    exists (
      select 1 from public.bookings b
      where b.id = booking_id
        and (b.customer_id = auth.uid() or public.can_manage_listing(b.listing_id))
    )
    or public.current_app_role() = 'admin'
  );
drop policy if exists mitra_chat_send_participants on public.chat_messages;
create policy mitra_chat_send_participants on public.chat_messages
  for insert to authenticated
  with check (
    sender_id = auth.uid()
    and exists (
      select 1 from public.bookings b
      where b.id = booking_id
        and (b.customer_id = auth.uid() or public.can_manage_listing(b.listing_id))
    )
  );

grant select on public.invoices to authenticated;
drop policy if exists mitra_invoice_read_participants on public.invoices;
create policy mitra_invoice_read_participants on public.invoices
  for select to authenticated
  using (
    customer_id = auth.uid()
    or exists (
      select 1 from public.bookings b
      where b.id = booking_id and public.can_manage_listing(b.listing_id)
    )
    or public.current_app_role() = 'admin'
  );

grant select, insert, delete on public.favorites to authenticated;
drop policy if exists mitra_favorites_owner_manage on public.favorites;
create policy mitra_favorites_owner_manage on public.favorites
  for all to authenticated
  using (customer_id = auth.uid())
  with check (customer_id = auth.uid());

grant select, insert, update, delete on public.owner_expenses to authenticated;
drop policy if exists mitra_owner_expenses_manage on public.owner_expenses;
create policy mitra_owner_expenses_manage on public.owner_expenses
  for all to authenticated
  using (public.can_manage_listing(listing_id))
  with check (public.can_manage_listing(listing_id));

grant select, insert, update on public.owner_payment_accounts to authenticated;
drop policy if exists mitra_owner_payment_account_manage on public.owner_payment_accounts;
create policy mitra_owner_payment_account_manage on public.owner_payment_accounts
  for all to authenticated
  using (
    owner_id = auth.uid() and public.current_app_role() = 'kos_owner'
  )
  with check (
    owner_id = auth.uid() and public.current_app_role() = 'kos_owner'
  );

grant select, insert on public.owner_payment_submissions to authenticated;
drop policy if exists mitra_payment_submission_read_participants on public.owner_payment_submissions;
create policy mitra_payment_submission_read_participants
  on public.owner_payment_submissions for select to authenticated
  using (
    payer_id = auth.uid()
    or owner_id = auth.uid()
    or public.current_app_role() = 'admin'
  );
drop policy if exists mitra_customer_submit_payment_proof on public.owner_payment_submissions;
create policy mitra_customer_submit_payment_proof
  on public.owner_payment_submissions for insert to authenticated
  with check (
    payer_id = auth.uid()
    and public.current_app_role() = 'customer'
    and status = 'pending'
    and exists (
      select 1
      from public.invoices i
      join public.bookings b on b.id = i.booking_id
      join public.kos_listings l on l.id = b.listing_id
      where i.id = owner_payment_submissions.invoice_id
        and i.booking_id = owner_payment_submissions.booking_id
        and i.customer_id = auth.uid()
        and l.owner_id = owner_payment_submissions.owner_id
        and i.status = 'unpaid'
        and owner_payment_submissions.amount = i.amount + i.late_fee - i.paid_amount
    )
    and split_part(owner_payment_submissions.proof_path, '/', 1) = auth.uid()::text
  );

grant select, insert, update on public.owner_verifications to authenticated;
drop policy if exists mitra_verification_read_owner_admin on public.owner_verifications;
create policy mitra_verification_read_owner_admin on public.owner_verifications
  for select to authenticated
  using (owner_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists mitra_owner_submit_verification on public.owner_verifications;
create policy mitra_owner_submit_verification on public.owner_verifications
  for insert to authenticated
  with check (
    owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
    and status = 'submitted'
  );
drop policy if exists mitra_owner_resubmit_verification on public.owner_verifications;
create policy mitra_owner_resubmit_verification on public.owner_verifications
  for update to authenticated
  using (owner_id = auth.uid() and public.current_app_role() = 'kos_owner')
  with check (
    owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
    and status = 'submitted'
  );
drop policy if exists mitra_admin_review_verification on public.owner_verifications;
create policy mitra_admin_review_verification on public.owner_verifications
  for update to authenticated
  using (public.current_app_role() = 'admin')
  with check (public.current_app_role() = 'admin');

create or replace function public.sync_mitra_owner_verified()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  update public.profiles
  set owner_verified = (new.status = 'approved')
  where id = new.owner_id;
  return new;
end;
$$;
drop trigger if exists mitra_owner_verification_sync on public.owner_verifications;
create trigger mitra_owner_verification_sync
  after insert or update of status on public.owner_verifications
  for each row execute function public.sync_mitra_owner_verified();

-- Keep profile creation connected to Supabase Auth for new sign-ups.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql security definer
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

create or replace function public.create_owner_invoice(
  p_booking_id uuid,
  p_due_at timestamptz
)
returns uuid
language plpgsql security definer
set search_path = public
as $$
declare new_invoice_id uuid;
begin
  if public.current_app_role() <> 'kos_owner' then
    raise exception 'Hanya akun mitra yang dapat membuat tagihan.';
  end if;

  insert into public.invoices
    (booking_id, customer_id, listing_name, amount, due_at, status)
  select b.id, b.customer_id, l.name, l.monthly_price, p_due_at, 'unpaid'
  from public.bookings b
  join public.kos_listings l on l.id = b.listing_id
  where b.id = p_booking_id
    and b.status = 'accepted'
    and b.kind = 'booking'
    and l.owner_id = auth.uid()
  on conflict (booking_id) do nothing
  returning id into new_invoice_id;

  if new_invoice_id is null then
    raise exception 'Booking belum diterima, bukan milik mitra ini, atau sudah ditagih.';
  end if;
  return new_invoice_id;
end;
$$;

create or replace function public.mark_owner_invoice_paid(p_invoice_id uuid)
returns void
language plpgsql security definer
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.invoices i
    join public.bookings b on b.id = i.booking_id
    join public.kos_listings l on l.id = b.listing_id
    where i.id = p_invoice_id
      and i.status <> 'void'
      and (l.owner_id = auth.uid() and public.current_app_role() = 'kos_owner'
           or public.current_app_role() = 'admin')
  ) then
    raise exception 'Tagihan bukan milik akun mitra ini.';
  end if;

  update public.invoices
  set status = 'paid', paid_amount = amount + late_fee
  where id = p_invoice_id and status <> 'void';
end;
$$;

create or replace function public.review_owner_payment_submission(
  p_submission_id uuid,
  p_approve boolean,
  p_reason text default null
)
returns void
language plpgsql security definer
set search_path = public
as $$
declare payment_row public.owner_payment_submissions%rowtype;
begin
  select * into payment_row
  from public.owner_payment_submissions
  where id = p_submission_id
  for update;

  if not found or payment_row.status <> 'pending' then
    raise exception 'Bukti pembayaran tidak ditemukan atau sudah diperiksa.';
  end if;
  if not (
    payment_row.owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
    or public.current_app_role() = 'admin'
  ) then
    raise exception 'Akun ini tidak dapat memeriksa bukti tersebut.';
  end if;

  update public.owner_payment_submissions
  set status = case when p_approve then 'approved' else 'rejected' end,
      rejection_reason = case when p_approve then null else p_reason end,
      reviewed_at = now(),
      reviewed_by = auth.uid()
  where id = p_submission_id;

  if p_approve then
    update public.invoices
    set status = 'paid', paid_amount = amount + late_fee
    where id = payment_row.invoice_id and status = 'unpaid';
  end if;
end;
$$;

create or replace function public.validate_mitra_booking_room()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  if new.room_id is not null and not exists (
    select 1 from public.kos_rooms r
    where r.id = new.room_id and r.listing_id = new.listing_id
  ) then
    raise exception 'Kamar harus berasal dari kos yang sama dengan booking.';
  end if;
  return new;
end;
$$;
drop trigger if exists mitra_booking_room_matches_listing on public.bookings;
create trigger mitra_booking_room_matches_listing
  before insert or update of room_id, listing_id on public.bookings
  for each row execute function public.validate_mitra_booking_room();

create or replace function public.assign_owner_booking_room(
  p_booking_id uuid,
  p_room_id uuid,
  p_move_out date default null
)
returns void
language plpgsql security definer
set search_path = public
as $$
declare target_listing_id uuid;
begin
  select b.listing_id into target_listing_id
  from public.bookings b
  join public.kos_listings l on l.id = b.listing_id
  where b.id = p_booking_id
    and b.status = 'accepted'
    and b.kind = 'booking'
    and l.owner_id = auth.uid()
    and public.current_app_role() = 'kos_owner'
  for update of b;
  if target_listing_id is null then
    raise exception 'Booking diterima tidak ditemukan untuk kos milik akun ini.';
  end if;
  if not exists (
    select 1 from public.kos_rooms r
    where r.id = p_room_id
      and r.listing_id = target_listing_id
      and r.status = 'available'
  ) then
    raise exception 'Pilih kamar kosong dari kos yang sama.';
  end if;
  update public.bookings
  set room_id = p_room_id, move_out = p_move_out
  where id = p_booking_id;
  update public.kos_rooms set status = 'occupied' where id = p_room_id;
end;
$$;

revoke all on function public.create_owner_invoice(uuid, timestamptz) from public, anon;
revoke all on function public.mark_owner_invoice_paid(uuid) from public, anon;
revoke all on function public.review_owner_payment_submission(uuid, boolean, text) from public, anon;
revoke all on function public.assign_owner_booking_room(uuid, uuid, date) from public, anon;
grant execute on function public.create_owner_invoice(uuid, timestamptz) to authenticated;
grant execute on function public.mark_owner_invoice_paid(uuid) to authenticated;
grant execute on function public.review_owner_payment_submission(uuid, boolean, text) to authenticated;
grant execute on function public.assign_owner_booking_room(uuid, uuid, date) to authenticated;

insert into storage.buckets(id, name, public)
values ('ktp-verification', 'ktp-verification', false),
       ('payment-proofs', 'payment-proofs', false)
on conflict (id) do update set public = false;

drop policy if exists mitra_verification_file_read on storage.objects;
create policy mitra_verification_file_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'ktp-verification'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.current_app_role() = 'admin'
    )
  );
drop policy if exists mitra_verification_file_upload on storage.objects;
create policy mitra_verification_file_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
drop policy if exists mitra_payment_proof_read on storage.objects;
create policy mitra_payment_proof_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.current_app_role() = 'admin'
      or exists (
        select 1 from public.owner_payment_submissions s
        where s.proof_path = name and s.owner_id = auth.uid()
      )
    )
  );
drop policy if exists mitra_payment_proof_upload on storage.objects;
create policy mitra_payment_proof_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-proofs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

commit;
