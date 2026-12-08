-- Mitra owner verification contract shared with the admin application.
-- Run this migration once in the shared Supabase project's SQL Editor.

begin;

alter table public.owner_verifications
  add column if not exists legal_name text,
  add column if not exists phone text,
  add column if not exists bank_name text,
  add column if not exists account_holder text,
  add column if not exists account_number text,
  add column if not exists ktp_object_path text,
  add column if not exists selfie_object_path text,
  add column if not exists ktp_path text,
  add column if not exists selfie_path text,
  add column if not exists status text not null default 'draft',
  add column if not exists submitted_at timestamptz,
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid references public.profiles(id),
  add column if not exists review_note text,
  add column if not exists rejection_reason text,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.owner_verifications
  alter column status set default 'draft';

alter table public.owner_verifications
  drop constraint if exists owner_verifications_status_check;
alter table public.owner_verifications
  add constraint owner_verifications_status_check
  check (status in ('draft', 'pending', 'submitted', 'approved', 'rejected'));

create unique index if not exists owner_verifications_owner_id_uidx
  on public.owner_verifications(owner_id);

alter table public.owner_verifications
  drop constraint if exists owner_verifications_ktp_path_check;
alter table public.owner_verifications
  add constraint owner_verifications_ktp_path_check
  check (ktp_object_path is null or
         ktp_object_path like owner_id::text || '/ktp.%');

alter table public.owner_verifications
  drop constraint if exists owner_verifications_selfie_path_check;
alter table public.owner_verifications
  add constraint owner_verifications_selfie_path_check
  check (selfie_object_path is null or
         selfie_object_path like owner_id::text || '/selfie.%');

create or replace function public.sync_owner_verification_legacy_paths()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.ktp_path := new.ktp_object_path;
  new.selfie_path := new.selfie_object_path;
  return new;
end;
$$;

drop trigger if exists a_sync_owner_verification_legacy_paths
  on public.owner_verifications;
create trigger a_sync_owner_verification_legacy_paths
before insert or update
on public.owner_verifications
for each row execute function public.sync_owner_verification_legacy_paths();

-- Permit owners to edit only the draft/rejected payload. Status and review
-- fields can change only through an admin action or the submit RPC below.
create or replace function public.protect_owner_verification_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_admin boolean;
  v_is_owner boolean;
  v_rpc_submit boolean :=
    coalesce(current_setting('app.owner_verification_submit', true), 'off') = 'on';
  v_draft_insert boolean :=
    coalesce(current_setting('app.owner_verification_draft_insert', true), 'off') = 'on';
begin
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  ) into v_is_admin;

  if v_is_admin then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if v_draft_insert and new.status = 'draft' then
      return new;
    end if;
    raise exception 'Hanya sistem atau admin yang dapat membuat data verifikasi.'
      using errcode = '42501';
  end if;

  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'kos_owner'
  ) into v_is_owner;

  if not v_is_owner or auth.uid() is distinct from old.owner_id
     or new.owner_id is distinct from old.owner_id then
    raise exception 'Tidak memiliki akses untuk mengubah data verifikasi Mitra.'
      using errcode = '42501';
  end if;

  if old.status not in ('draft', 'rejected') then
    raise exception 'Data verifikasi terkunci selama ditinjau atau setelah disetujui.'
      using errcode = '42501';
  end if;

  if v_rpc_submit then
    if new.status <> 'submitted'
       or (to_jsonb(new) - array[
         'status', 'submitted_at', 'reviewed_at', 'reviewed_by',
         'review_note', 'rejection_reason', 'updated_at'
       ]) is distinct from (to_jsonb(old) - array[
         'status', 'submitted_at', 'reviewed_at', 'reviewed_by',
         'review_note', 'rejection_reason', 'updated_at'
       ]) then
      raise exception 'Pengiriman verifikasi hanya boleh mengubah status melalui RPC.'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if (to_jsonb(new) - array[
       'legal_name', 'phone', 'bank_name', 'account_holder', 'account_number',
       'ktp_object_path', 'selfie_object_path', 'ktp_path', 'selfie_path',
       'updated_at'
     ]) is distinct from (to_jsonb(old) - array[
       'legal_name', 'phone', 'bank_name', 'account_holder', 'account_number',
       'ktp_object_path', 'selfie_object_path', 'ktp_path', 'selfie_path',
       'updated_at'
     ]) then
    raise exception 'Status dan catatan tinjauan hanya dapat diubah melalui proses admin.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

-- Replace any earlier trigger attached to the protection function.
do $$
declare
  v_trigger record;
begin
  for v_trigger in
    select t.tgname
    from pg_trigger t
    where t.tgrelid = 'public.owner_verifications'::regclass
      and not t.tgisinternal
      and t.tgfoid = to_regprocedure('public.protect_owner_verification_changes()')
  loop
    execute format('drop trigger %I on public.owner_verifications', v_trigger.tgname);
  end loop;
end;
$$;

drop trigger if exists protect_owner_verification_changes
  on public.owner_verifications;
create trigger protect_owner_verification_changes
before insert or update on public.owner_verifications
for each row execute function public.protect_owner_verification_changes();

create or replace function public.create_owner_verification_draft()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'kos_owner' then
    perform set_config('app.owner_verification_draft_insert', 'on', true);
    insert into public.owner_verifications(owner_id, status)
    values (new.id, 'draft')
    on conflict (owner_id) do nothing;
    perform set_config('app.owner_verification_draft_insert', 'off', true);
  end if;
  return new;
end;
$$;

drop trigger if exists create_owner_verification_draft
  on public.profiles;
create trigger create_owner_verification_draft
after insert or update on public.profiles
for each row execute function public.create_owner_verification_draft();

-- Backfill the draft row for Mitra accounts that already exist.
select set_config('app.owner_verification_draft_insert', 'on', true);
insert into public.owner_verifications(owner_id, status)
select p.id, 'draft'
from public.profiles p
where p.role = 'kos_owner'
on conflict (owner_id) do nothing;
select set_config('app.owner_verification_draft_insert', 'off', true);

alter table public.owner_verifications enable row level security;
grant select, update on public.owner_verifications to authenticated;
revoke insert, delete on public.owner_verifications from authenticated, anon;

drop policy if exists mitra_owner_verification_read_owner_admin
  on public.owner_verifications;
create policy mitra_owner_verification_read_owner_admin
on public.owner_verifications for select to authenticated
using (
  owner_id = auth.uid()
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

drop policy if exists mitra_owner_verification_admin_review
  on public.owner_verifications;
create policy mitra_owner_verification_admin_review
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

drop policy if exists mitra_owner_submit_verification
  on public.owner_verifications;
drop policy if exists mitra_verify_insert_owner
  on public.owner_verifications;
drop policy if exists mitra_owner_resubmit_verification
  on public.owner_verifications;
drop policy if exists mitra_verify_update_owner
  on public.owner_verifications;
drop policy if exists owner_verifications_update_owner_draft
  on public.owner_verifications;
create policy owner_verifications_update_owner_draft
on public.owner_verifications for update to authenticated
using (
  owner_id = auth.uid()
  and status in ('draft', 'rejected')
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'kos_owner'
  )
)
with check (
  owner_id = auth.uid()
  and status in ('draft', 'rejected')
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'kos_owner'
  )
);

-- Restrictive guards also constrain older permissive policies left by earlier
-- compatibility scripts, so they cannot reopen submitted owner rows.
drop policy if exists mitra_owner_verification_guard_select
  on public.owner_verifications;
create policy mitra_owner_verification_guard_select
on public.owner_verifications as restrictive for select to authenticated
using (
  owner_id = auth.uid()
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

drop policy if exists mitra_owner_verification_guard_update
  on public.owner_verifications;
create policy mitra_owner_verification_guard_update
on public.owner_verifications as restrictive for update to authenticated
using (
  (owner_id = auth.uid() and status in ('draft', 'rejected'))
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
)
with check (
  (owner_id = auth.uid() and status in ('draft', 'rejected'))
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

drop policy if exists mitra_owner_verification_guard_insert
  on public.owner_verifications;
create policy mitra_owner_verification_guard_insert
on public.owner_verifications as restrictive for insert to authenticated
with check (
  exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

drop policy if exists mitra_owner_verification_guard_delete
  on public.owner_verifications;
create policy mitra_owner_verification_guard_delete
on public.owner_verifications as restrictive for delete to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

insert into storage.buckets(id, name, public)
values ('ktp-verification', 'ktp-verification', false)
on conflict (id) do update set public = false;

drop policy if exists mitra_verify_files_read on storage.objects;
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

drop policy if exists mitra_verify_files_upload on storage.objects;
create policy mitra_verify_files_upload
on storage.objects for insert to authenticated
with check (
  bucket_id = 'ktp-verification'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists mitra_verify_files_update on storage.objects;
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

drop policy if exists mitra_verify_files_delete on storage.objects;
create policy mitra_verify_files_delete
on storage.objects for delete to authenticated
using (
  bucket_id = 'ktp-verification'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists mitra_verify_files_select_guard on storage.objects;
create policy mitra_verify_files_select_guard
on storage.objects as restrictive for select to authenticated
using (
  bucket_id <> 'ktp-verification'
  or (storage.foldername(name))[1] = auth.uid()::text
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  )
);

drop policy if exists mitra_verify_files_insert_guard on storage.objects;
create policy mitra_verify_files_insert_guard
on storage.objects as restrictive for insert to authenticated
with check (
  bucket_id <> 'ktp-verification'
  or (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists mitra_verify_files_update_guard on storage.objects;
create policy mitra_verify_files_update_guard
on storage.objects as restrictive for update to authenticated
using (
  bucket_id <> 'ktp-verification'
  or (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id <> 'ktp-verification'
  or (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists mitra_verify_files_delete_guard on storage.objects;
create policy mitra_verify_files_delete_guard
on storage.objects as restrictive for delete to authenticated
using (
  bucket_id <> 'ktp-verification'
  or (storage.foldername(name))[1] = auth.uid()::text
);

create or replace function public.submit_owner_verification()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid := auth.uid();
  v_verification public.owner_verifications%rowtype;
begin
  if v_owner_id is null or not exists (
    select 1 from public.profiles p
    where p.id = v_owner_id and p.role = 'kos_owner'
  ) then
    raise exception 'Silakan masuk sebagai Mitra untuk mengirim verifikasi.'
      using errcode = '42501';
  end if;

  select * into v_verification
  from public.owner_verifications
  where owner_id = v_owner_id
  for update;

  if not found then
    raise exception 'Data draft verifikasi tidak ditemukan.';
  end if;
  if v_verification.status not in ('draft', 'rejected') then
    raise exception 'Verifikasi hanya dapat dikirim dari status draft atau ditolak.';
  end if;
  if nullif(btrim(v_verification.legal_name), '') is null
     or nullif(btrim(v_verification.phone), '') is null
     or nullif(btrim(v_verification.bank_name), '') is null
     or nullif(btrim(v_verification.account_holder), '') is null
     or nullif(btrim(v_verification.account_number), '') is null then
    raise exception 'Lengkapi nama, telepon, dan rekening sebelum mengirim.';
  end if;
  if v_verification.ktp_object_path is null
     or v_verification.ktp_object_path not like v_owner_id::text || '/ktp.%'
     or not exists (
       select 1 from storage.objects o
       where o.bucket_id = 'ktp-verification'
         and o.name = v_verification.ktp_object_path
     ) then
    raise exception 'Foto KTP belum tersedia di bucket verifikasi.';
  end if;
  if v_verification.selfie_object_path is null
     or v_verification.selfie_object_path not like v_owner_id::text || '/selfie.%'
     or not exists (
       select 1 from storage.objects o
       where o.bucket_id = 'ktp-verification'
         and o.name = v_verification.selfie_object_path
     ) then
    raise exception 'Foto selfie belum tersedia di bucket verifikasi.';
  end if;

  perform set_config('app.owner_verification_submit', 'on', true);
  update public.owner_verifications
  set status = 'submitted',
      submitted_at = now(),
      reviewed_at = null,
      reviewed_by = null,
      review_note = null,
      rejection_reason = null,
      updated_at = now()
  where owner_id = v_owner_id;
  perform set_config('app.owner_verification_submit', 'off', true);
end;
$$;

revoke all on function public.submit_owner_verification()
  from public, anon, authenticated;
grant execute on function public.submit_owner_verification() to authenticated;

-- Archive listings instead of deleting booking/invoice relationships. This
-- keeps paid history intact while removing the kos from owner listing queries.
alter table public.kos_listings
  add column if not exists deleted_at timestamptz;

create index if not exists kos_listings_active_owner_idx
  on public.kos_listings(owner_id, created_at desc)
  where deleted_at is null;

create or replace function public.archive_owner_listing(p_listing_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Silakan masuk kembali untuk menghapus kos.'
      using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'kos_owner'
  ) then
    raise exception 'Aksi ini hanya tersedia untuk akun Mitra.'
      using errcode = '42501';
  end if;

  select listing.owner_id into v_owner_id
  from public.kos_listings listing
  where listing.id = p_listing_id
  for update;

  if v_owner_id is null or v_owner_id <> auth.uid() then
    raise exception 'Kos tidak ditemukan atau bukan milik akun ini.'
      using errcode = '42501';
  end if;

  if exists (
    select 1 from public.kos_rooms room
    where room.listing_id = p_listing_id and room.status = 'occupied'
  ) or exists (
    select 1 from public.bookings booking
    where booking.listing_id = p_listing_id and booking.status = 'accepted'
  ) then
    raise exception 'Kos masih memiliki kamar terisi atau booking yang sudah dikonfirmasi. Selesaikan dulu sebelum menghapus kos.'
      using errcode = '23514';
  end if;

  update public.bookings
  set status = 'cancelled'
  where listing_id = p_listing_id and status = 'pending';

  update public.kos_listings
  set deleted_at = coalesce(deleted_at, now())
  where id = p_listing_id and owner_id = auth.uid();
end;
$$;

revoke all on function public.archive_owner_listing(uuid)
  from public, anon;
grant execute on function public.archive_owner_listing(uuid)
  to authenticated;

notify pgrst, 'reload schema';
commit;
