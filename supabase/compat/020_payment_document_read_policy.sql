-- Restore signed URL access for private payment proof and QR objects.
-- Does not create or modify application data tables.

begin;

create or replace function public.can_read_payment_document_for_current_user(
  p_object_name text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null and (
    split_part(p_object_name, '/', 1) = auth.uid()::text
    or exists (
      select 1
      from public.owner_payment_qr q
      join public.kos_listings l on l.owner_id = q.owner_id
      where q.object_path = p_object_name
        and (q.owner_id = auth.uid() or l.status = 'approved')
    )
    or exists (
      select 1
      from public.payment_submissions s
      join public.invoices i on i.id = s.invoice_id
      join public.bookings b on b.id = i.booking_id
      join public.kos_listings l on l.id = b.listing_id
      where s.proof_object_path = p_object_name
        and (s.customer_id = auth.uid() or l.owner_id = auth.uid())
    )
  );
$$;

revoke all on function public.can_read_payment_document_for_current_user(text)
  from public, anon;
grant execute on function public.can_read_payment_document_for_current_user(text)
  to authenticated;

drop policy if exists payment_documents_read_participants on storage.objects;
create policy payment_documents_read_participants
on storage.objects for select to authenticated
using (
  bucket_id = 'payment-documents'
  and public.can_read_payment_document_for_current_user(name)
);

commit;
notify pgrst, 'reload schema';
