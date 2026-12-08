-- Bank transfer and e-wallet destinations for the shared Kos/Mitra app.
-- Run after 018_static_qr_payment_review.sql.

begin;

create table if not exists public.owner_payment_methods (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  bank_name text,
  bank_account_holder text,
  bank_account_number text,
  wallet_provider text,
  wallet_account_holder text,
  wallet_account_number text,
  updated_at timestamptz not null default now(),
  constraint owner_payment_methods_bank_complete_check check (
    (bank_name is null and bank_account_holder is null and bank_account_number is null)
    or (nullif(btrim(bank_name), '') is not null
        and nullif(btrim(bank_account_holder), '') is not null
        and nullif(btrim(bank_account_number), '') is not null)
  ),
  constraint owner_payment_methods_wallet_complete_check check (
    (wallet_provider is null and wallet_account_holder is null and wallet_account_number is null)
    or (nullif(btrim(wallet_provider), '') is not null
        and nullif(btrim(wallet_account_holder), '') is not null
        and nullif(btrim(wallet_account_number), '') is not null)
  )
);

-- Seed existing verified bank details without overwriting methods already edited.
insert into public.owner_payment_methods(
  owner_id, bank_name, bank_account_holder, bank_account_number
)
select owner_id, nullif(btrim(bank_name), ''),
       nullif(btrim(account_holder), ''), nullif(btrim(account_number), '')
from public.owner_verifications
where nullif(btrim(bank_name), '') is not null
  and nullif(btrim(account_holder), '') is not null
  and nullif(btrim(account_number), '') is not null
on conflict (owner_id) do nothing;

alter table public.owner_payment_methods enable row level security;
grant select, insert, update, delete on public.owner_payment_methods
  to authenticated;

drop policy if exists owner_payment_methods_owner_manage
  on public.owner_payment_methods;
create policy owner_payment_methods_owner_manage
on public.owner_payment_methods for all to authenticated
using (
  owner_id = auth.uid()
  and exists (select 1 from public.profiles p
              where p.id = auth.uid() and p.role = 'kos_owner')
)
with check (
  owner_id = auth.uid()
  and exists (select 1 from public.profiles p
              where p.id = auth.uid() and p.role = 'kos_owner')
);

drop policy if exists owner_payment_methods_read_for_approved_listing
  on public.owner_payment_methods;
create policy owner_payment_methods_read_for_approved_listing
on public.owner_payment_methods for select to authenticated
using (exists (
  select 1 from public.kos_listings l
  where l.owner_id = owner_payment_methods.owner_id
    and l.status = 'approved'
));

commit;
notify pgrst, 'reload schema';
