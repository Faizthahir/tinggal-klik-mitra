-- Extensions used by the Mitra owner screens. Run in Supabase SQL Editor
-- after the existing profile/auth and sync-security migrations.

alter table public.kos_rooms
  add column if not exists room_type text not null default 'standard',
  add column if not exists size_sqm numeric(7,2),
  add column if not exists facilities text[] not null default '{}';

alter table public.invoices
  add column if not exists late_fee integer not null default 0,
  add column if not exists paid_amount integer not null default 0;

create table if not exists public.owner_payment_accounts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  bank_name text not null,
  account_name text not null,
  account_number text not null,
  updated_at timestamptz not null default now()
);

alter table public.owner_payment_accounts enable row level security;
grant select, insert, update on public.owner_payment_accounts to authenticated;
drop policy if exists owner_payment_account_manage on public.owner_payment_accounts;
create policy owner_payment_account_manage
  on public.owner_payment_accounts for all to authenticated
  using (
    owner_id = auth.uid()
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'kos_owner')
  )
  with check (
    owner_id = auth.uid()
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'kos_owner')
  );

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'kos_rooms_size_sqm_nonnegative'
      and conrelid = 'public.kos_rooms'::regclass
  ) then
    alter table public.kos_rooms
      add constraint kos_rooms_size_sqm_nonnegative
      check (size_sqm is null or size_sqm > 0);
  end if;
end $$;

create table if not exists public.owner_payment_submissions (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  payer_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  amount integer not null check (amount > 0),
  method text not null default 'transfer',
  proof_path text not null,
  status text not null default 'pending'
    check (status in ('pending','approved','rejected')),
  rejection_reason text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id)
);

create index if not exists owner_payment_submissions_owner_status_idx
  on public.owner_payment_submissions(owner_id, status, submitted_at desc);
create index if not exists owner_payment_submissions_invoice_idx
  on public.owner_payment_submissions(invoice_id, submitted_at desc);

alter table public.owner_payment_submissions enable row level security;
grant select, insert on public.owner_payment_submissions to authenticated;

drop policy if exists owner_payment_submissions_participant_read
  on public.owner_payment_submissions;
create policy owner_payment_submissions_participant_read
  on public.owner_payment_submissions for select to authenticated
  using (
    payer_id = auth.uid()
    or owner_id = auth.uid()
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  );

drop policy if exists owner_payment_submissions_customer_insert
  on public.owner_payment_submissions;
create policy owner_payment_submissions_customer_insert
  on public.owner_payment_submissions for insert to authenticated
  with check (
    payer_id = auth.uid()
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
    )
  );

create table if not exists public.owner_verifications (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  ktp_object_path text,
  selfie_object_path text,
  status text not null default 'draft'
    check (status in ('draft','submitted','approved','rejected')),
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

alter table public.owner_verifications
  add column if not exists status text not null default 'draft',
  add column if not exists ktp_object_path text,
  add column if not exists selfie_object_path text,
  add column if not exists submitted_at timestamptz,
  add column if not exists review_note text,
  add column if not exists ktp_path text,
  add column if not exists selfie_path text,
  add column if not exists rejection_reason text,
  add column if not exists reviewed_by uuid references public.profiles(id),
  add column if not exists reviewed_at timestamptz,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.owner_verifications enable row level security;
grant select, insert, update on public.owner_verifications to authenticated;

drop policy if exists owner_verifications_participant_read
  on public.owner_verifications;
create policy owner_verifications_participant_read
  on public.owner_verifications for select to authenticated
  using (
    owner_id = auth.uid()
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  );

drop policy if exists owner_verifications_owner_submit
  on public.owner_verifications;
create policy owner_verifications_owner_submit
  on public.owner_verifications for all to authenticated
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and status = 'submitted'
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'kos_owner')
  );

drop policy if exists owner_verifications_admin_review
  on public.owner_verifications;
create policy owner_verifications_admin_review
  on public.owner_verifications for update to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'))
  with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'));

create or replace function public.sync_owner_verification_flag()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.profiles
  set owner_verified = (new.status = 'approved')
  where id = new.owner_id;
  return new;
end;
$$;

drop trigger if exists owner_verification_sync_profile on public.owner_verifications;
create trigger owner_verification_sync_profile
  after insert or update of status on public.owner_verifications
  for each row execute function public.sync_owner_verification_flag();

insert into storage.buckets (id, name, public)
values ('ktp-verification', 'ktp-verification', false),
       ('payment-proofs', 'payment-proofs', false)
on conflict (id) do update set public = false;

drop policy if exists mitra_private_docs_read on storage.objects;
create policy mitra_private_docs_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'ktp-verification'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
    )
  );

drop policy if exists mitra_private_docs_upload on storage.objects;
create policy mitra_private_docs_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists owner_payment_proof_read on storage.objects;
create policy owner_payment_proof_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (
        select 1 from public.owner_payment_submissions s
        where s.proof_path = name and s.owner_id = auth.uid()
      )
      or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
    )
  );

drop policy if exists owner_payment_proof_upload on storage.objects;
create policy owner_payment_proof_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-proofs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create or replace function public.mark_owner_invoice_paid(p_invoice_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.invoices i
    join public.bookings b on b.id = i.booking_id
    join public.kos_listings l on l.id = b.listing_id
    join public.profiles p on p.id = auth.uid()
    where i.id = p_invoice_id
      and (l.owner_id = auth.uid() or p.role = 'admin')
      and p.role in ('kos_owner','admin')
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
) returns void
language plpgsql
security definer
set search_path = public
as $$
declare submission public.owner_payment_submissions%rowtype;
begin
  select * into submission
  from public.owner_payment_submissions
  where id = p_submission_id
  for update;

  if not found then
    raise exception 'Bukti pembayaran tidak ditemukan.';
  end if;
  if submission.status <> 'pending' then
    raise exception 'Bukti pembayaran ini sudah diperiksa.';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.role in ('kos_owner','admin')
      and (p.role = 'admin' or p.id = submission.owner_id)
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
    where id = submission.invoice_id and status <> 'void';
  end if;
end;
$$;

grant execute on function public.mark_owner_invoice_paid(uuid) to authenticated;
grant execute on function public.review_owner_payment_submission(uuid, boolean, text)
  to authenticated;
