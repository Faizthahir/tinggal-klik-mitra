-- Shared Tinggal Klik Kos/Mitra data model. All timestamps are timestamptz (UTC).
create extension if not exists postgis with schema extensions;
create extension if not exists btree_gist;

create table if not exists public.owner_verifications (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null unique references public.profiles(id) on delete cascade,
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 ktp_path text not null, selfie_path text not null, rejection_reason text,
 reviewed_by uuid references public.profiles(id), reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.properties (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles(id),
 name text not null, description text not null default '', address text not null, district text not null default '',
 location extensions.geography(point,4326) not null,
 property_type text not null default 'campur' check(property_type in ('putra','putri','campur')),
 rules text not null default '', status text not null default 'menunggu_moderasi' check(status in ('menunggu_moderasi','aktif','ditolak','nonaktif','diturunkan')),
 moderation_note text, rating numeric(3,2) not null default 0 check(rating between 0 and 5),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists properties_location_gix on public.properties using gist(location);
create index if not exists properties_filter_idx on public.properties(status,district,property_type);
create table if not exists public.rooms (
 id uuid primary key default gen_random_uuid(), property_id uuid not null references public.properties(id) on delete cascade,
 number text not null, room_type text not null default 'standard', size_sqm numeric(7,2), price_daily bigint,
 price_monthly bigint not null check(price_monthly>=0), price_yearly bigint, deposit_amount bigint not null default 0,
 capacity integer not null default 1 check(capacity>0), occupied integer not null default 0 check(occupied>=0),
 status text not null default 'kosong' check(status in ('kosong','terisi','perawatan')),
 facilities text[] not null default '{}', photos text[] not null default '{}', created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(property_id,number)
);
create index if not exists rooms_price_idx on public.rooms(price_monthly) where status='kosong';
create table if not exists public.bookings (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id), owner_id uuid not null references public.profiles(id),
 property_id uuid not null references public.properties(id), room_id uuid not null references public.rooms(id),
 start_at timestamptz not null, end_at timestamptz not null, status text not null default 'menunggu_konfirmasi'
 check(status in ('menunggu_konfirmasi','dikonfirmasi','menunggu_pembayaran','aktif','selesai','ditolak','dibatalkan','kedaluwarsa')),
 total_amount bigint not null default 0, expires_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check(end_at>start_at)
);
create index if not exists bookings_room_status_idx on public.bookings(room_id,status,start_at,end_at);
create table if not exists public.surveys (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id), owner_id uuid not null references public.profiles(id), scheduled_at timestamptz not null, status text not null default 'menunggu' check(status in ('menunggu','dikonfirmasi','ditolak','selesai','dibatalkan')), notes text not null default '', created_at timestamptz not null default now());
create table if not exists public.tenancies (id uuid primary key default gen_random_uuid(), booking_id uuid unique references public.bookings(id), user_id uuid not null references public.profiles(id), owner_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id), room_id uuid not null references public.rooms(id), start_at timestamptz not null, end_at timestamptz not null, status text not null default 'aktif' check(status in ('aktif','selesai','dihentikan')), due_day integer not null default 1 check(due_day between 1 and 28), billing_cycle text not null default 'monthly' check(billing_cycle in ('monthly','quarterly','yearly')), late_fee_kind text not null default 'fixed' check(late_fee_kind in ('fixed','percent')), late_fee_value bigint not null default 0, grace_days integer not null default 0, max_late_fee bigint not null default 0, created_at timestamptz not null default now());
create table if not exists public.invoices (id uuid primary key default gen_random_uuid(), tenancy_id uuid not null references public.tenancies(id), user_id uuid not null references public.profiles(id), owner_id uuid not null references public.profiles(id), period_start timestamptz not null, period_end timestamptz not null, due_at timestamptz not null, subtotal bigint not null default 0, late_fee bigint not null default 0, total bigint not null default 0, paid_amount bigint not null default 0, status text not null default 'belum_bayar' check(status in ('belum_bayar','sebagian','lunas','terlambat','dibatalkan')), created_at timestamptz not null default now(), unique(tenancy_id,period_start));
create index if not exists invoices_due_idx on public.invoices(status,due_at);
create table if not exists public.invoice_items (id uuid primary key default gen_random_uuid(), invoice_id uuid not null references public.invoices(id) on delete cascade, label text not null, quantity numeric(10,2) not null default 1, unit_amount bigint not null, amount bigint not null, created_at timestamptz not null default now());
create table if not exists public.payments (id uuid primary key default gen_random_uuid(), invoice_id uuid references public.invoices(id), booking_id uuid references public.bookings(id), payer_id uuid not null references public.profiles(id), owner_id uuid references public.profiles(id), amount bigint not null check(amount>0), method text not null check(method in ('midtrans','transfer_manual','tunai')), status text not null default 'pending' check(status in ('pending','paid','rejected','failed','refunded')), gateway_transaction_id text unique, proof_path text, rejection_reason text, paid_at timestamptz, created_at timestamptz not null default now());
create unique index if not exists one_pending_invoice_payment on public.payments(invoice_id) where invoice_id is not null and status='pending';
create unique index if not exists one_pending_booking_payment on public.payments(booking_id) where booking_id is not null and status='pending';
create table if not exists public.deposits (id uuid primary key default gen_random_uuid(), tenancy_id uuid not null references public.tenancies(id), amount bigint not null, refunded_amount bigint not null default 0, damage_deduction bigint not null default 0, status text not null default 'held' check(status in ('held','partially_refunded','refunded')), updated_at timestamptz not null default now());
create table if not exists public.complaints (id uuid primary key default gen_random_uuid(), tenancy_id uuid references public.tenancies(id), user_id uuid not null references public.profiles(id), owner_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id), category text not null, description text not null, photo_paths text[] not null default '{}', status text not null default 'open' check(status in ('open','in_progress','resolved','rejected')), created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table if not exists public.reviews (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id) on delete cascade, tenancy_id uuid unique references public.tenancies(id), rating integer not null check(rating between 1 and 5), cleanliness integer check(cleanliness between 1 and 5), location_rating integer check(location_rating between 1 and 5), facilities_rating integer check(facilities_rating between 1 and 5), owner_rating integer check(owner_rating between 1 and 5), price_rating integer check(price_rating between 1 and 5), body text not null default '', status text not null default 'published' check(status in ('published','hidden')), created_at timestamptz not null default now());
create table if not exists public.favorites (user_id uuid not null references public.profiles(id) on delete cascade, property_id uuid not null references public.properties(id) on delete cascade, created_at timestamptz not null default now(), primary key(user_id,property_id));
create table if not exists public.conversations (id uuid primary key default gen_random_uuid(), property_id uuid references public.properties(id), user_id uuid not null references public.profiles(id), owner_id uuid not null references public.profiles(id), created_at timestamptz not null default now(), unique(property_id,user_id,owner_id));
create table if not exists public.messages (id uuid primary key default gen_random_uuid(), conversation_id uuid not null references public.conversations(id) on delete cascade, sender_id uuid not null references public.profiles(id), body text not null default '', image_path text, read_at timestamptz, created_at timestamptz not null default now(), check(length(body)>0 or image_path is not null));
create table if not exists public.notifications (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade, title text not null, body text not null, data jsonb not null default '{}', read_at timestamptz, created_at timestamptz not null default now());
create table if not exists public.device_tokens (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade, token text not null unique, platform text not null, created_at timestamptz not null default now());
create table if not exists public.vouchers (id uuid primary key default gen_random_uuid(), code text unique not null, discount_kind text not null check(discount_kind in ('fixed','percent')), discount_value bigint not null, starts_at timestamptz not null, ends_at timestamptz not null, usage_limit integer, is_active boolean not null default true);
create table if not exists public.announcements (id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id) on delete cascade, title text not null, body text not null, created_at timestamptz not null default now());
create table if not exists public.expenses (id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles(id), property_id uuid not null references public.properties(id) on delete cascade, label text not null, amount bigint not null check(amount>=0), spent_at timestamptz not null default now());
create table if not exists public.facilities (id uuid primary key default gen_random_uuid(), name text unique not null, icon text not null default 'check');
create table if not exists public.property_facilities (property_id uuid not null references public.properties(id) on delete cascade, facility_id uuid not null references public.facilities(id) on delete cascade, primary key(property_id,facility_id));
create table if not exists public.audit_logs (id bigint generated always as identity primary key, actor_id uuid, table_name text not null, record_id text not null, action text not null, old_data jsonb, new_data jsonb, created_at timestamptz not null default now());
create table if not exists public.settings (key text primary key, value jsonb not null, updated_at timestamptz not null default now());

create or replace function public.capture_audit_log() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 insert into public.audit_logs(actor_id,table_name,record_id,action,old_data,new_data)
 values(auth.uid(),tg_table_name,coalesce(to_jsonb(new)->>'id',to_jsonb(old)->>'id'),tg_op,to_jsonb(old),to_jsonb(new));
 return coalesce(new,old);
end; $$;
do $$ declare table_to_audit text; begin
 foreach table_to_audit in array array['owner_verifications','properties','rooms','bookings','invoices','payments'] loop
  execute format('drop trigger if exists audit_%I on public.%I',table_to_audit,table_to_audit);
  execute format('create trigger audit_%I after insert or update or delete on public.%I for each row execute function public.capture_audit_log()',table_to_audit,table_to_audit);
 end loop;
end $$;

do $$ declare tbl text; begin
 foreach tbl in array array['owner_verifications','properties','rooms','bookings','complaints'] loop
  execute format('drop trigger if exists set_updated_at_%I on public.%I',tbl,tbl);
  execute format('create trigger set_updated_at_%I before update on public.%I for each row execute function public.set_updated_at()',tbl,tbl);
 end loop;
end $$;

create or replace function public.is_property_owner(property_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.properties p where p.id=$1 and p.owner_id=auth.uid()) $$;
create or replace function public.owner_can_publish(property_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.owner_verifications v where v.owner_id=auth.uid() and v.status='approved') $$;
create or replace function public.is_active_user() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.profiles p where p.id=auth.uid() and not p.is_blocked) $$;
create or replace function public.is_super_admin() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='admin' and p.is_super_admin and not p.is_blocked) $$;

create or replace function public.nearby_properties(lat double precision,lng double precision,radius_m integer default 5000,max_price bigint default null)
returns table(id uuid,name text,address text,district text,latitude double precision,longitude double precision,starting_price bigint,rating numeric)
language sql stable security definer set search_path='' as $$
 select p.id,p.name,p.address,p.district,extensions.st_y(p.location::extensions.geometry),extensions.st_x(p.location::extensions.geometry),min(r.price_monthly),p.rating
 from public.properties p left join public.rooms r on r.property_id=p.id and r.status='kosong'
 where p.status='aktif' and extensions.st_dwithin(p.location,extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography,greatest(radius_m,0))
 and (max_price is null or r.price_monthly<=max_price) group by p.id order by p.location <-> extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography
$$;
grant execute on function public.nearby_properties(double precision,double precision,integer,bigint) to anon,authenticated;

-- Lock the room row and check overlapping active requests in one transaction to prevent race bookings.
create or replace function public.create_booking(p_room_id uuid,p_start timestamptz,p_end timestamptz) returns uuid
language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype; p public.properties%rowtype; result_id uuid;
begin
 if not public.is_active_user() then raise exception 'Akun tidak aktif atau sesi tidak valid'; end if;
 if p_start<now() or p_end<=p_start then raise exception 'Periode booking tidak valid'; end if;
 select * into r from public.rooms where id=p_room_id for update;
 if not found or r.status<>'kosong' then raise exception 'Kamar tidak tersedia'; end if;
 select * into p from public.properties where id=r.property_id and status='aktif';
 if not found then raise exception 'Kos tidak aktif'; end if;
 if exists(select 1 from public.bookings b where b.room_id=p_room_id and b.status in ('menunggu_konfirmasi','dikonfirmasi','menunggu_pembayaran','aktif') and tstzrange(b.start_at,b.end_at,'[)') && tstzrange(p_start,p_end,'[)')) then raise exception 'Jadwal kamar sudah terisi'; end if;
 insert into public.bookings(user_id,owner_id,property_id,room_id,start_at,end_at,status,total_amount,expires_at)
 values(auth.uid(),p.owner_id,p.id,r.id,p_start,p_end,'menunggu_konfirmasi',r.price_monthly*greatest(1,(extract(year from age(p_end,p_start))*12+extract(month from age(p_end,p_start))+case when extract(day from age(p_end,p_start))>0 then 1 else 0 end)::bigint),now()+interval '24 hours') returning id into result_id;
 return result_id;
end; $$;
grant execute on function public.create_booking(uuid,timestamptz,timestamptz) to authenticated;

create or replace function public.start_conversation(p_property_id uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare owner_profile uuid; conversation_result uuid;
begin
 if not public.is_active_user() then raise exception 'Akun tidak aktif atau sesi tidak valid'; end if;
 select owner_id into owner_profile from public.properties where id=p_property_id and status='aktif';
 if owner_profile is null then raise exception 'Kos tidak tersedia'; end if;
 insert into public.conversations(property_id,user_id,owner_id) values(p_property_id,auth.uid(),owner_profile)
 on conflict(property_id,user_id,owner_id) do update set property_id=excluded.property_id returning id into conversation_result;
 return conversation_result;
end; $$;
grant execute on function public.start_conversation(uuid) to authenticated;

create or replace function public.create_survey(p_property_id uuid,p_scheduled_at timestamptz,p_notes text default '') returns uuid
language plpgsql security definer set search_path='' as $$
declare owner_profile uuid; survey_id uuid;
begin
 if not public.is_active_user() then raise exception 'Akun tidak aktif atau sesi tidak valid'; end if;
 if p_scheduled_at<now() then raise exception 'Jadwal survei harus di masa depan'; end if;
 select owner_id into owner_profile from public.properties where id=p_property_id and status='aktif';
 if owner_profile is null then raise exception 'Kos tidak tersedia'; end if;
 insert into public.surveys(user_id,property_id,owner_id,scheduled_at,notes) values(auth.uid(),p_property_id,owner_profile,p_scheduled_at,p_notes) returning id into survey_id;
 return survey_id;
end; $$;
grant execute on function public.create_survey(uuid,timestamptz,text) to authenticated;

create or replace function public.respond_booking(p_booking_id uuid,p_accept boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active_user() then raise exception 'Akun tidak aktif'; end if;
 update public.bookings set status=case when p_accept then 'dikonfirmasi' else 'ditolak' end
 where id=p_booking_id and owner_id=auth.uid() and status='menunggu_konfirmasi';
 if not found then raise exception 'Booking tidak tersedia untuk ditanggapi'; end if;
end; $$;
grant execute on function public.respond_booking(uuid,boolean) to authenticated;

create or replace function public.moderate_property(p_property_id uuid,p_approve boolean,p_note text default null) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Akses admin diperlukan'; end if;
 update public.properties set status=case when p_approve then 'aktif' else 'ditolak' end,moderation_note=p_note
 where id=p_property_id and status='menunggu_moderasi';
 if not found then raise exception 'Listing tidak menunggu moderasi'; end if;
end; $$;
grant execute on function public.moderate_property(uuid,boolean,text) to authenticated;

create or replace function public.generate_invoices() returns integer language plpgsql security definer set search_path='' as $$
declare inserted_count integer; jakarta_month_start timestamp without time zone;
begin
 if extract(day from now() at time zone 'Asia/Jakarta')<>1 then return 0; end if;
 jakarta_month_start:=date_trunc('month',now() at time zone 'Asia/Jakarta');
 insert into public.invoices(tenancy_id,user_id,owner_id,period_start,period_end,due_at,subtotal,total)
 select t.id,t.user_id,t.owner_id,periods.period_start,periods.period_end,periods.period_start+make_interval(days=>t.due_day-1),r.price_monthly*periods.months,r.price_monthly*periods.months
 from public.tenancies t join public.rooms r on r.id=t.room_id
 cross join lateral (select (case t.billing_cycle when 'quarterly' then date_trunc('quarter',jakarta_month_start) when 'yearly' then date_trunc('year',jakarta_month_start) else jakarta_month_start end) at time zone 'Asia/Jakarta' as period_start,
 (case t.billing_cycle when 'quarterly' then date_trunc('quarter',jakarta_month_start)+interval '3 months' when 'yearly' then date_trunc('year',jakarta_month_start)+interval '1 year' else jakarta_month_start+interval '1 month' end) at time zone 'Asia/Jakarta' as period_end,
 case t.billing_cycle when 'quarterly' then 3 when 'yearly' then 12 else 1 end as months) periods
 where t.status='aktif' and (t.billing_cycle='monthly' or (t.billing_cycle='quarterly' and extract(month from now() at time zone 'Asia/Jakarta') in (1,4,7,10)) or (t.billing_cycle='yearly' and extract(month from now() at time zone 'Asia/Jakarta')=1))
 and not exists(select 1 from public.invoices i where i.tenancy_id=t.id and i.period_start=periods.period_start);
 get diagnostics inserted_count=row_count; return inserted_count;
end; $$;
create or replace function public.generate_invoice_reminders() returns integer language plpgsql security definer set search_path='' as $$
declare created_count integer;
begin
 with due_reminders as (
  select i.user_id,i.id invoice_id,reminder.label
  from public.invoices i cross join (values (7,'H-7'),(3,'H-3'),(1,'H-1')) reminder(days_before,label)
  where i.status in ('belum_bayar','sebagian') and (i.due_at at time zone 'Asia/Jakarta')::date=(now() at time zone 'Asia/Jakarta')::date+reminder.days_before
  union all
  select i.user_id,i.id,'Terlambat' from public.invoices i
  where i.status='terlambat' and (i.due_at at time zone 'Asia/Jakarta')::date=(now() at time zone 'Asia/Jakarta')::date-1
 )
 insert into public.notifications(user_id,title,body,data)
 select d.user_id,'Pengingat tagihan',case when d.label='Terlambat' then 'Tagihan Anda sudah jatuh tempo.' else 'Tagihan akan jatuh tempo dalam '||substring(d.label from 3)||' hari.' end,jsonb_build_object('invoice_id',d.invoice_id,'reminder',d.label)
 from due_reminders d where not exists(select 1 from public.notifications n where n.user_id=d.user_id and n.data->>'invoice_id'=d.invoice_id::text and n.data->>'reminder'=d.label and n.created_at::date=(now() at time zone 'Asia/Jakarta')::date);
 get diagnostics created_count=row_count; return created_count;
end; $$;
-- 19:00 UTC is 02:00 WIB on the next local date; the function runs only on local day 1.
do $$ begin if exists(select 1 from pg_extension where extname='pg_cron') then
 perform cron.schedule('tinggal-klik-generate-invoices','0 19 * * *','select public.generate_invoices()');
 perform cron.schedule('tinggal-klik-expire-bookings','*/15 * * * *','update public.bookings set status=''kedaluwarsa'' where status in (''menunggu_konfirmasi'',''dikonfirmasi'',''menunggu_pembayaran'') and expires_at < now()');
 perform cron.schedule('tinggal-klik-late-fees','5 17 * * *','select public.apply_late_fees()');
 perform cron.schedule('tinggal-klik-invoice-reminders','15 19 * * *','select public.generate_invoice_reminders()');
end if; exception when undefined_table or undefined_function then null; end $$;

create or replace function public.apply_late_fees() returns integer language plpgsql security definer set search_path='' as $$
declare changed integer;
begin
 with fee_rows as (
  select i.id, i.subtotal + case when t.max_late_fee=0 then raw_fee else least(t.max_late_fee,raw_fee) end as new_total,
   case when t.max_late_fee=0 then raw_fee else least(t.max_late_fee,raw_fee) end as new_fee
  from public.invoices i join public.tenancies t on t.id=i.tenancy_id
  cross join lateral (select greatest(0,
  (case when t.late_fee_kind='percent' then (greatest(0,i.subtotal-i.paid_amount) * t.late_fee_value / 100) * greatest(0,((now() at time zone 'Asia/Jakarta')::date-(i.due_at at time zone 'Asia/Jakarta')::date)-t.grace_days) else 0 end)
   + (case when t.late_fee_kind='fixed' then t.late_fee_value * greatest(0,((now() at time zone 'Asia/Jakarta')::date-(i.due_at at time zone 'Asia/Jakarta')::date)-t.grace_days) else 0 end)
  )::bigint as raw_fee) fee
  where i.status in ('belum_bayar','sebagian','terlambat') and (i.due_at at time zone 'Asia/Jakarta')::date < (now() at time zone 'Asia/Jakarta')::date
 )
 update public.invoices i set late_fee=f.new_fee,total=f.new_total,status='terlambat'
 from fee_rows f where i.id=f.id;
 get diagnostics changed=row_count; return changed;
end; $$;

-- Add chat rows to Supabase Realtime only once; live updates stay protected by table RLS.
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='messages') then alter publication supabase_realtime add table public.messages; end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='notifications') then alter publication supabase_realtime add table public.notifications; end if;
end $$;

-- RLS is enabled for every application table, including admin/audit tables.
alter table public.owner_verifications enable row level security;
alter table public.properties enable row level security;
alter table public.rooms enable row level security;
alter table public.bookings enable row level security;
alter table public.surveys enable row level security;
alter table public.tenancies enable row level security;
alter table public.invoices enable row level security;
alter table public.invoice_items enable row level security;
alter table public.payments enable row level security;
alter table public.deposits enable row level security;
alter table public.complaints enable row level security;
alter table public.reviews enable row level security;
alter table public.favorites enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;
alter table public.vouchers enable row level security;
alter table public.announcements enable row level security;
alter table public.expenses enable row level security;
alter table public.facilities enable row level security;
alter table public.property_facilities enable row level security;
alter table public.audit_logs enable row level security;
alter table public.settings enable row level security;

create policy "verification own or admin read" on public.owner_verifications for select to authenticated using(owner_id=auth.uid() or public.is_admin());
create policy "owner submit verification" on public.owner_verifications for insert to authenticated with check(owner_id=auth.uid() and public.is_owner() and public.is_active_user());
create policy "admin reviews verification" on public.owner_verifications for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy "public active properties" on public.properties for select to anon,authenticated using(status='aktif' or owner_id=auth.uid() or public.is_admin());
create policy "verified owner creates listing" on public.properties for insert to authenticated with check(owner_id=auth.uid() and public.is_owner() and public.owner_can_publish(id));
create policy "property owner or admin updates" on public.properties for update to authenticated using(public.is_property_owner(id) or public.is_admin()) with check(public.is_property_owner(id) or public.is_admin());
create policy "public rooms of active properties" on public.rooms for select to anon,authenticated using(exists(select 1 from public.properties p where p.id=property_id and (p.status='aktif' or p.owner_id=auth.uid() or public.is_admin())));
create policy "verified property owner manages rooms" on public.rooms for all to authenticated using((public.is_property_owner(property_id) and public.owner_can_publish(property_id)) or public.is_admin()) with check((public.is_property_owner(property_id) and public.owner_can_publish(property_id)) or public.is_admin());
create policy "booking participants read" on public.bookings for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "survey participants read" on public.surveys for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "tenancy participants read" on public.tenancies for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "invoice participants read" on public.invoices for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "invoice items participant read" on public.invoice_items for select to authenticated using(exists(select 1 from public.invoices i where i.id=invoice_id and (i.user_id=auth.uid() or i.owner_id=auth.uid() or public.is_admin())));
create policy "payment participant read" on public.payments for select to authenticated using(payer_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "payer submits payment" on public.payments for insert to authenticated with check(payer_id=auth.uid());
create policy "deposit participants read" on public.deposits for select to authenticated using(exists(select 1 from public.tenancies t where t.id=tenancy_id and (t.user_id=auth.uid() or t.owner_id=auth.uid())) or public.is_admin());
create policy "complaint participants read" on public.complaints for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "users submit own complaint" on public.complaints for insert to authenticated with check(user_id=auth.uid() and public.is_active_user());
create policy "public published reviews" on public.reviews for select to anon,authenticated using(status='published' or user_id=auth.uid() or public.is_admin());
create policy "users submit own review after tenancy" on public.reviews for insert to authenticated with check(user_id=auth.uid() and public.is_active_user() and exists(select 1 from public.tenancies t where t.user_id=auth.uid() and t.property_id=reviews.property_id and t.status in ('aktif','selesai')));
create policy "admin moderates reviews" on public.reviews for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy "favorite own rows" on public.favorites for all to authenticated using(user_id=auth.uid() and public.is_active_user()) with check(user_id=auth.uid() and public.is_active_user());
create policy "conversation participants read" on public.conversations for select to authenticated using(user_id=auth.uid() or owner_id=auth.uid() or public.is_admin());
create policy "user creates conversation for active listing" on public.conversations for insert to authenticated with check(user_id=auth.uid() and public.is_active_user() and exists(select 1 from public.properties p where p.id=property_id and p.owner_id=owner_id and p.status='aktif'));
create policy "message participants read" on public.messages for select to authenticated using(exists(select 1 from public.conversations c where c.id=conversation_id and (c.user_id=auth.uid() or c.owner_id=auth.uid())));
create policy "participants send message" on public.messages for insert to authenticated with check(sender_id=auth.uid() and public.is_active_user() and exists(select 1 from public.conversations c where c.id=conversation_id and (c.user_id=auth.uid() or c.owner_id=auth.uid())));
create policy "own notifications" on public.notifications for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "own device tokens" on public.device_tokens for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "currently valid vouchers" on public.vouchers for select to anon,authenticated using(is_active and now() between starts_at and ends_at);
create policy "property announcements audience" on public.announcements for select to authenticated using(owner_id=auth.uid() or exists(select 1 from public.tenancies t where t.property_id=announcements.property_id and t.user_id=auth.uid() and t.status='aktif'));
create policy "owner manages announcements" on public.announcements for all to authenticated using(owner_id=auth.uid() or public.is_admin()) with check(owner_id=auth.uid() or public.is_admin());
create policy "owner manages expenses" on public.expenses for all to authenticated using(owner_id=auth.uid() or public.is_admin()) with check(owner_id=auth.uid() or public.is_admin());
create policy "facility catalog public" on public.facilities for select to anon,authenticated using(true);
create policy "public property facilities" on public.property_facilities for select to anon,authenticated using(exists(select 1 from public.properties p where p.id=property_id and p.status='aktif'));
create policy "admin reads audit logs" on public.audit_logs for select to authenticated using(public.is_admin());
create policy "safe settings public" on public.settings for select to anon,authenticated using(key in ('admin_fee','booking_expiry_hours','refund_policy'));
create policy "admin manages general settings" on public.settings for all to authenticated using(public.is_admin() and key not in ('commission_rate','platform_payout_rules')) with check(public.is_admin() and key not in ('commission_rate','platform_payout_rules'));
create policy "super admin manages commission settings" on public.settings for all to authenticated using(public.is_super_admin() and key in ('commission_rate','platform_payout_rules')) with check(public.is_super_admin() and key in ('commission_rate','platform_payout_rules'));

create or replace view public.public_properties with (security_invoker=true) as select id,name,description,address,district,location,property_type,rules,rating,created_at from public.properties where status='aktif';
create or replace view public.public_rooms with (security_invoker=true) as select r.id,r.property_id,r.number,r.room_type,r.size_sqm,r.price_daily,r.price_monthly,r.price_yearly,r.capacity,r.occupied,r.status,r.facilities,r.photos from public.rooms r join public.properties p on p.id=r.property_id where p.status='aktif';
create or replace view public.public_reviews with (security_invoker=true) as select r.id,r.property_id,r.rating,r.cleanliness,r.location_rating,r.facilities_rating,r.owner_rating,r.price_rating,r.body,r.created_at from public.reviews r where r.status='published';
grant select on public.public_properties,public.public_rooms,public.public_reviews to anon,authenticated;
-- Security-invoker views need underlying table grants; RLS still limits visible rows.
grant select on public.properties,public.rooms,public.reviews,public.profiles,public.facilities,public.property_facilities to anon,authenticated;
grant select,insert,update,delete on public.owner_verifications,public.bookings,public.surveys,public.tenancies,public.invoices,public.invoice_items,public.payments,public.deposits,public.complaints,public.favorites,public.conversations,public.messages,public.notifications,public.device_tokens,public.vouchers,public.announcements,public.expenses,public.property_facilities to authenticated;
grant select on public.vouchers to anon;
grant select,insert,update,delete on public.settings to authenticated;
grant select on public.settings to anon,authenticated;
grant select on public.audit_logs to authenticated;
grant select,insert,delete on public.properties to authenticated;
grant update(name,description,address,district,location,property_type,rules) on public.properties to authenticated;
grant select,insert,update,delete on public.rooms to authenticated;
grant usage,select on all sequences in schema public to authenticated;
revoke insert,update,delete on public.profiles from authenticated,anon;

comment on policy "public active properties" on public.properties is 'Guests and authenticated users see active listings; owners see their own drafts and admins see all.';
comment on policy "verified owner creates listing" on public.properties is 'Only approved owners can submit new listings; the database enforces verification.';
comment on policy "verified property owner manages rooms" on public.rooms is 'Only the verified owner of the related property or an admin can manage rooms.';
comment on policy "booking participants read" on public.bookings is 'A booking is visible only to its renter, property owner, or an admin.';
comment on policy "favorite own rows" on public.favorites is 'A user can read and change only their own favorites.';
comment on policy "public published reviews" on public.reviews is 'Guests see published reviews; authors and admins may also see their review rows.';
comment on policy "conversation participants read" on public.conversations is 'Only the renter, owner, or admin may read a conversation.';
comment on policy "participants send message" on public.messages is 'Messages can only be sent by an authenticated conversation participant.';
comment on policy "verification own or admin read" on public.owner_verifications is 'Only the verified owner and admins can inspect a verification record.';
comment on policy "admin reviews verification" on public.owner_verifications is 'Only admins can approve or reject an owner verification.';
comment on policy "property owner or admin updates" on public.properties is 'Owners can edit listing details; admins can moderate through the protected RPC.';
comment on policy "public rooms of active properties" on public.rooms is 'Guests can only see rooms attached to active listings.';
comment on policy "survey participants read" on public.surveys is 'Survey requests are visible only to the requesting renter, owner, and admin.';
comment on policy "tenancy participants read" on public.tenancies is 'A rental contract is private to its renter, owner, and admin.';
comment on policy "invoice participants read" on public.invoices is 'An invoice is private to its renter, owner, and admin.';
comment on policy "invoice items participant read" on public.invoice_items is 'Invoice line items inherit visibility from the parent invoice.';
comment on policy "payment participant read" on public.payments is 'Payment details are restricted to payer, owner, and admin.';
comment on policy "payer submits payment" on public.payments is 'Only a signed-in payer can submit a pending payment record.';
comment on policy "deposit participants read" on public.deposits is 'Deposit data is visible only to the renter, owner, or admin.';
comment on policy "complaint participants read" on public.complaints is 'Maintenance complaints are visible only to their renter, owner, and admin.';
comment on policy "users submit own complaint" on public.complaints is 'An active user may submit a complaint only under their own account.';
comment on policy "admin moderates reviews" on public.reviews is 'Only admins can hide or restore reviews.';
comment on policy "currently valid vouchers" on public.vouchers is 'Public clients can see only vouchers within their active date window.';
comment on policy "owner manages announcements" on public.announcements is 'A property owner or admin can publish and manage announcements.';
comment on policy "owner manages expenses" on public.expenses is 'Financial expenses remain private to the owner or admin.';
comment on policy "facility catalog public" on public.facilities is 'The safe facility catalog is public read-only reference data.';
comment on policy "public property facilities" on public.property_facilities is 'Facility associations are visible only for active listings.';
comment on policy "safe settings public" on public.settings is 'Only safe, non-secret application settings are visible publicly.';
comment on policy "admin manages general settings" on public.settings is 'Admins manage general settings but cannot change platform commission or payout rules.';
comment on policy "super admin manages commission settings" on public.settings is 'Commission and payout policy are restricted to super admins.';

insert into storage.buckets(id,name,public) values('property-photos','property-photos',true),('ktp-verification','ktp-verification',false),('payment-proofs','payment-proofs',false),('complaint-photos','complaint-photos',false),('chat-images','chat-images',false),('avatars','avatars',true) on conflict(id) do nothing;
create policy "public property photo read" on storage.objects for select to anon,authenticated using(bucket_id='property-photos');
create policy "property owner uploads photos" on storage.objects for insert to authenticated with check(bucket_id='property-photos' and public.is_property_owner((storage.foldername(name))[1]::uuid));
create policy "property owner deletes photos" on storage.objects for delete to authenticated using(bucket_id='property-photos' and public.is_property_owner((storage.foldername(name))[1]::uuid));
create policy "verification owner upload" on storage.objects for insert to authenticated with check(bucket_id='ktp-verification' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "verification owner/admin read" on storage.objects for select to authenticated using(bucket_id='ktp-verification' and ((storage.foldername(name))[1]=auth.uid()::text or public.is_admin()));
create policy "payment participant read" on storage.objects for select to authenticated using(bucket_id='payment-proofs' and ((storage.foldername(name))[1]=auth.uid()::text or public.is_admin() or exists(select 1 from public.payments pay where pay.proof_path=name and pay.owner_id=auth.uid())));
create policy "payment owner upload" on storage.objects for insert to authenticated with check(bucket_id='payment-proofs' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "complaint owner read" on storage.objects for select to authenticated using(bucket_id='complaint-photos' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "complaint owner upload" on storage.objects for insert to authenticated with check(bucket_id='complaint-photos' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "chat participant read" on storage.objects for select to authenticated using(bucket_id='chat-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "chat participant upload" on storage.objects for insert to authenticated with check(bucket_id='chat-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "public avatar read" on storage.objects for select to anon,authenticated using(bucket_id='avatars');
create policy "avatar owner manage" on storage.objects for all to authenticated using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
