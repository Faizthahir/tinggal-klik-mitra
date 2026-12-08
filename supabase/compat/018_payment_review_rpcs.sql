-- Replace payment review RPCs after 018_static_qr_payment_review.sql.
begin;
-- Remove the old RPC first: PostgreSQL cannot change its OUT row type.
drop function if exists public.owner_pending_payment_submissions();

create function public.owner_pending_payment_submissions()
returns table (
  id uuid,
  invoice_id uuid,
  customer_id uuid,
  payment_method text,
  proof_object_path text,
  status text,
  owner_note text,
  submitted_at timestamptz,
  listing_id uuid,
  listing_name text,
  customer_name text,
  amount bigint,
  due_at timestamptz
)
language sql
security definer
set search_path = ''
as $$
  select s.id, s.invoice_id, s.customer_id, s.payment_method,
         s.proof_object_path, s.status, s.owner_note, s.submitted_at,
         l.id, l.name, coalesce(p.display_name, 'Penghuni'),
         (i.amount + coalesce(i.late_fee, 0) - coalesce(i.paid_amount, 0)),
         i.due_at
  from public.payment_submissions s
  join public.invoices i on i.id = s.invoice_id
  join public.bookings b on b.id = i.booking_id
  join public.kos_listings l on l.id = b.listing_id
  left join public.profiles p on p.id = s.customer_id
  where s.status = 'pending'
    and l.owner_id = auth.uid()
    and exists (select 1 from public.profiles me
                where me.id = auth.uid() and me.role = 'kos_owner')
  order by s.submitted_at asc;
$$;

drop function if exists public.review_payment_submission(uuid, boolean, text);

create function public.review_payment_submission(
  p_submission_id uuid,
  p_approve boolean,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_submission public.payment_submissions%rowtype;
  v_owner_id uuid;
  v_invoice_status text;
begin
  if auth.uid() is null or not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'kos_owner'
  ) then
    raise exception 'Aksi ini hanya tersedia untuk Mitra.' using errcode = '42501';
  end if;

  select s.* into v_submission
  from public.payment_submissions s
  where s.id = p_submission_id
  for update;
  if not found or v_submission.status <> 'pending' then
    raise exception 'Bukti pembayaran tidak ditemukan atau sudah ditinjau.';
  end if;

  select l.owner_id, i.status into v_owner_id, v_invoice_status
  from public.invoices i
  join public.bookings b on b.id = i.booking_id
  join public.kos_listings l on l.id = b.listing_id
  where i.id = v_submission.invoice_id;
  if v_owner_id is distinct from auth.uid() then
    raise exception 'Bukti ini bukan untuk kos milik akun Mitra ini.'
      using errcode = '42501';
  end if;
  if p_approve and v_invoice_status <> 'unpaid' then
    raise exception 'Tagihan sudah tidak berstatus belum dibayar.';
  end if;
  if not p_approve and nullif(btrim(p_note), '') is null then
    raise exception 'Isi alasan singkat untuk menolak bukti.';
  end if;

  update public.payment_submissions
  set status = case when p_approve then 'approved' else 'rejected' end,
      owner_note = case when p_approve then null else btrim(p_note) end,
      reviewed_at = now(),
      reviewed_by = auth.uid()
  where id = p_submission_id;

  if p_approve then
    update public.invoices
    set status = 'paid', paid_amount = amount + coalesce(late_fee, 0)
    where id = v_submission.invoice_id
      and status = 'unpaid';
  end if;
end;
$$;

revoke all on function public.owner_pending_payment_submissions()
  from public, anon;
revoke all on function public.review_payment_submission(uuid, boolean, text)
  from public, anon;
grant execute on function public.owner_pending_payment_submissions()
  to authenticated;
grant execute on function public.review_payment_submission(uuid, boolean, text)
  to authenticated;


commit;
notify pgrst, 'reload schema';
