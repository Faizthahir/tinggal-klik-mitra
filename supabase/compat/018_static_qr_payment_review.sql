-- Static QRIS and payment proof review contract for the shared Kos/Mitra app.
-- Run before 019_owner_payment_methods.sql in Supabase SQL Editor.

begin;

create table if not exists public.owner_payment_qr (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  object_path text not null,
  updated_at timestamptz not null default now(),
  constraint owner_payment_qr_path_check
    check (object_path like owner_id::text || '/qr.%')
);

create table if not exists public.payment_submissions (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id),
  customer_id uuid not null references public.profiles(id),
  payment_method text not null
    check (payment_method in ('qris', 'bank_transfer', 'e_wallet')),
  proof_object_path text not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  owner_note text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id),
  constraint payment_submissions_proof_path_check
    check (proof_object_path like customer_id::text || '/proof.%')
);

create unique index if not exists payment_submissions_one_pending_per_invoice
  on public.payment_submissions(invoice_id) where status = 'pending';
create index if not exists payment_submissions_customer_recent_idx
  on public.payment_submissions(customer_id, submitted_at desc);

alter table public.owner_payment_qr enable row level security;
alter table public.payment_submissions enable row level security;
grant select, insert, update, delete on public.owner_payment_qr to authenticated;
grant select, insert on public.payment_submissions to authenticated;

drop policy if exists owner_payment_qr_owner_manage on public.owner_payment_qr;
create policy owner_payment_qr_owner_manage
on public.owner_payment_qr for all to authenticated
using (owner_id = auth.uid())
with check (
  owner_id = auth.uid()
  and exists (select 1 from public.profiles p
              where p.id = auth.uid() and p.role = 'kos_owner')
);

drop policy if exists owner_payment_qr_read_for_approved_listing
  on public.owner_payment_qr;
create policy owner_payment_qr_read_for_approved_listing
on public.owner_payment_qr for select to authenticated
using (exists (
  select 1 from public.kos_listings l
  where l.owner_id = owner_payment_qr.owner_id
    and l.status = 'approved'
));

drop policy if exists payment_submissions_participant_read
  on public.payment_submissions;
create policy payment_submissions_participant_read
on public.payment_submissions for select to authenticated
using (
  customer_id = auth.uid()
  or exists (
    select 1
    from public.invoices i
    join public.bookings b on b.id = i.booking_id
    join public.kos_listings l on l.id = b.listing_id
    where i.id = payment_submissions.invoice_id
      and l.owner_id = auth.uid()
  )
  or exists (select 1 from public.profiles p
             where p.id = auth.uid() and p.role = 'admin')
);

drop policy if exists payment_submissions_customer_insert
  on public.payment_submissions;
create policy payment_submissions_customer_insert
on public.payment_submissions for insert to authenticated
with check (
  customer_id = auth.uid()
  and status = 'pending'
  and reviewed_at is null
  and reviewed_by is null
  and split_part(proof_object_path, '/', 1) = auth.uid()::text
  and exists (
    select 1 from public.invoices i
    join public.bookings b on b.id = i.booking_id
    where i.id = payment_submissions.invoice_id
      and b.customer_id = auth.uid()
      and i.status = 'unpaid'
  )
);

insert into storage.buckets(id, name, public)
values ('payment-documents', 'payment-documents', false)
on conflict (id) do update set public = false;

drop policy if exists payment_documents_read_participants on storage.objects;
create policy payment_documents_read_participants on storage.objects
for select to authenticated
using (
  bucket_id = 'payment-documents'
  and (
    split_part(name, '/', 1) = auth.uid()::text
    or exists (
      select 1 from public.owner_payment_qr q
      join public.kos_listings l on l.owner_id = q.owner_id
      where q.object_path = name
        and (q.owner_id = auth.uid() or l.status = 'approved')
    )
    or exists (
      select 1
      from public.payment_submissions s
      join public.invoices i on i.id = s.invoice_id
      join public.bookings b on b.id = i.booking_id
      join public.kos_listings l on l.id = b.listing_id
      where s.proof_object_path = name
        and (s.customer_id = auth.uid() or l.owner_id = auth.uid())
    )
  )
);

drop policy if exists payment_documents_upload_own_files on storage.objects;
create policy payment_documents_upload_own_files on storage.objects
for insert to authenticated
with check (
  bucket_id = 'payment-documents'
  and split_part(name, '/', 1) = auth.uid()::text
  and (
    name like auth.uid()::text || '/qr.%'
    or name like auth.uid()::text || '/proof.%'
  )
);

commit;
notify pgrst, 'reload schema';
