-- Optional occupant details used by the owner Penghuni and Tagihan screens.
-- Run in Supabase SQL Editor after the existing bookings and kos_rooms tables.

alter table public.bookings
  add column if not exists room_id uuid
    references public.kos_rooms(id) on delete set null,
  add column if not exists move_out date;

create index if not exists bookings_room_id_idx
  on public.bookings(room_id);

create index if not exists bookings_listing_move_out_idx
  on public.bookings(listing_id, move_out)
  where move_out is not null;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'bookings_move_out_after_move_in'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_move_out_after_move_in
      check (move_out is null or move_out >= move_in);
  end if;
end $$;

create or replace function public.validate_booking_room_listing()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.room_id is not null and not exists (
    select 1
    from public.kos_rooms r
    where r.id = new.room_id
      and r.listing_id = new.listing_id
  ) then
    raise exception 'Kamar harus berasal dari kos yang sama dengan booking.';
  end if;
  return new;
end;
$$;

drop trigger if exists bookings_validate_room_listing on public.bookings;
create trigger bookings_validate_room_listing
  before insert or update of room_id, listing_id on public.bookings
  for each row execute function public.validate_booking_room_listing();

create or replace function public.assign_owner_booking_room(
  p_booking_id uuid,
  p_room_id uuid,
  p_move_out date default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  target_listing_id uuid;
begin
  select b.listing_id into target_listing_id
  from public.bookings b
  join public.kos_listings l on l.id = b.listing_id
  where b.id = p_booking_id
    and b.status = 'accepted'
    and b.kind = 'booking'
    and l.owner_id = auth.uid()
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
  set room_id = p_room_id,
      move_out = p_move_out
  where id = p_booking_id;

  update public.kos_rooms
  set status = 'occupied'
  where id = p_room_id;
end;
$$;

revoke all on function public.assign_owner_booking_room(uuid, uuid, date)
  from public;
grant execute on function public.assign_owner_booking_room(uuid, uuid, date)
  to authenticated;
