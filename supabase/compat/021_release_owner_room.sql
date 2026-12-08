-- When a Mitra marks a room vacant, close its active occupant booking too.
-- Uses the existing bookings.room_id and bookings.move_out columns.

begin;

create or replace function public.release_owner_room(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_listing_id uuid;
begin
  select r.listing_id into target_listing_id
  from public.kos_rooms r
  join public.kos_listings l on l.id = r.listing_id
  where r.id = p_room_id
    and l.owner_id = auth.uid()
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'kos_owner'
    )
  for update of r;

  if target_listing_id is null then
    raise exception 'Kamar tidak ditemukan atau bukan milik akun Mitra ini.'
      using errcode = '42501';
  end if;

  update public.bookings b
  set status = 'completed',
      move_out = greatest(b.move_in, current_date)
  where b.room_id = p_room_id
    and b.listing_id = target_listing_id
    and b.status = 'accepted'
    and b.kind = 'booking';

  update public.kos_rooms
  set status = 'available'
  where id = p_room_id;
end;
$$;

revoke all on function public.release_owner_room(uuid) from public, anon;
grant execute on function public.release_owner_room(uuid) to authenticated;

-- Keep the booking row in sync even when an older client updates the room
-- status directly instead of calling release_owner_room().
create or replace function public.complete_booking_when_room_vacated()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'available' and old.status is distinct from 'available' then
    update public.bookings b
    set status = 'completed',
        move_out = greatest(b.move_in, current_date)
    where b.room_id = new.id
      and b.listing_id = new.listing_id
      and b.status = 'accepted'
      and b.kind = 'booking';
  end if;
  return new;
end;
$$;

drop trigger if exists kos_rooms_complete_booking_when_vacated
  on public.kos_rooms;
create trigger kos_rooms_complete_booking_when_vacated
after update of status on public.kos_rooms
for each row
execute function public.complete_booking_when_room_vacated();

commit;
notify pgrst, 'reload schema';
