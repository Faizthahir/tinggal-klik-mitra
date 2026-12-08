-- Profil kos: keterangan alamat dan foto kos.
-- Jalankan di Supabase SQL Editor pada project yang dipakai aplikasi Mitra.

begin;

alter table public.kos_listings
  add column if not exists address_note text not null default '',
  add column if not exists photo_path text;

insert into storage.buckets (id, name, public)
values ('kos-photos', 'kos-photos', true)
on conflict (id) do update set public = true;

drop policy if exists mitra_kos_photo_public_read on storage.objects;
create policy mitra_kos_photo_public_read
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'kos-photos');

drop policy if exists mitra_kos_photo_owner_upload on storage.objects;
create policy mitra_kos_photo_owner_upload
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'kos-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'kos_owner'
    )
  );

drop policy if exists mitra_kos_photo_owner_update on storage.objects;
create policy mitra_kos_photo_owner_update
  on storage.objects for update to authenticated
  using (
    bucket_id = 'kos-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'kos-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists mitra_kos_photo_owner_delete on storage.objects;
create policy mitra_kos_photo_owner_delete
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'kos-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

notify pgrst, 'reload schema';
commit;
