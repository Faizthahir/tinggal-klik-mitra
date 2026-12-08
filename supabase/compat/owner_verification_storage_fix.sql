-- Repair/setup for Mitra KTP and selfie verification storage.
-- Apply in the Supabase SQL Editor for the same project used by the app.

begin;

create extension if not exists pgcrypto;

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
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id),
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Kept for compatibility with older app builds that used these names.
  ktp_path text,
  selfie_path text,
  rejection_reason text
);

-- Also repair a table that already exists but is missing one of these columns.
alter table public.owner_verifications
  add column if not exists legal_name text,
  add column if not exists phone text,
  add column if not exists bank_name text,
  add column if not exists account_holder text,
  add column if not exists account_number text,
  add column if not exists ktp_object_path text,
  add column if not exists selfie_object_path text,
  add column if not exists status text not null default 'draft',
  add column if not exists submitted_at timestamptz,
  add column if not exists review_note text,
  add column if not exists ktp_path text,
  add column if not exists selfie_path text,
  add column if not exists rejection_reason text,
  add column if not exists reviewed_by uuid references public.profiles(id),
  add column if not exists reviewed_at timestamptz,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

-- Keep `pending` for already-installed APKs; current app writes `submitted`.
-- Do not UPDATE existing rows here: this Supabase project has a protection
-- trigger that correctly rejects owner-verification data edits from clients.
alter table public.owner_verifications
  drop constraint if exists owner_verifications_status_check;
alter table public.owner_verifications
  alter column status set default 'draft',
  alter column status set not null,
  add constraint owner_verifications_status_check
    check (status in ('draft', 'pending', 'submitted', 'approved', 'rejected'));

create unique index if not exists owner_verifications_owner_id_uidx
  on public.owner_verifications(owner_id);

alter table public.owner_verifications enable row level security;
grant select, insert, update on public.owner_verifications to authenticated;

drop policy if exists mitra_verify_read_owner_admin
  on public.owner_verifications;
create policy mitra_verify_read_owner_admin
  on public.owner_verifications for select to authenticated
  using (
    owner_id = auth.uid()
    or exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );

drop policy if exists mitra_verify_insert_owner
  on public.owner_verifications;
drop policy if exists owner_verifications_owner_submit
  on public.owner_verifications;
drop policy if exists mitra_owner_submit_verification
  on public.owner_verifications;
create policy mitra_verify_insert_owner
  on public.owner_verifications for insert to authenticated
  with check (
    owner_id = auth.uid()
    and status in ('pending', 'submitted')
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'kos_owner'
    )
  );

drop policy if exists mitra_verify_update_owner
  on public.owner_verifications;
drop policy if exists mitra_owner_resubmit_verification
  on public.owner_verifications;
create policy mitra_verify_update_owner
  on public.owner_verifications for update to authenticated
  using (
    owner_id = auth.uid()
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'kos_owner'
    )
  )
  with check (
    owner_id = auth.uid()
    and status in ('pending', 'submitted')
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'kos_owner'
    )
  );

drop policy if exists mitra_verify_admin_review
  on public.owner_verifications;
create policy mitra_verify_admin_review
  on public.owner_verifications for update to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );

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

drop trigger if exists owner_verification_sync_profile
  on public.owner_verifications;
create trigger owner_verification_sync_profile
  after insert or update of status on public.owner_verifications
  for each row execute function public.sync_owner_verification_flag();

insert into storage.buckets(id, name, public)
values ('ktp-verification', 'ktp-verification', false)
on conflict (id) do update set public = false;

drop policy if exists mitra_verify_files_read
  on storage.objects;
create policy mitra_verify_files_read
  on storage.objects for select to authenticated
  using (
    bucket_id = 'ktp-verification'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'admin'
      )
    )
  );

drop policy if exists mitra_verify_files_upload
  on storage.objects;
create policy mitra_verify_files_upload
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists mitra_verify_files_update
  on storage.objects;
create policy mitra_verify_files_update
  on storage.objects for update to authenticated
  using (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists mitra_verify_files_delete
  on storage.objects;
create policy mitra_verify_files_delete
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'ktp-verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Ask PostgREST to reload its column cache after this transaction commits.
notify pgrst, 'reload schema';

commit;
