begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

select ok((select relrowsecurity from pg_class where oid='public.profiles'::regclass), 'profiles enforces RLS');
select ok((select relrowsecurity from pg_class where oid='public.properties'::regclass), 'properties enforces RLS');
select ok((select relrowsecurity from pg_class where oid='public.rooms'::regclass), 'rooms enforces RLS');
select ok(has_table_privilege('anon','public.public_properties','select'), 'anon can read the safe listing view');
select ok(has_table_privilege('anon','public.public_rooms','select'), 'anon can read the safe room view');
select ok(not has_table_privilege('anon','public.owner_verifications','select'), 'anon cannot read owner verification rows');
select ok(not has_table_privilege('anon','public.profiles','select'), 'anon cannot read profile rows');
select ok(not has_column_privilege('authenticated','public.profiles','role','update'), 'authenticated cannot change profile roles');
select ok(not exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname in ('owner_verifications','properties','rooms','bookings','surveys','tenancies','invoices','invoice_items','payments','deposits','complaints','reviews','favorites','conversations','messages','notifications','device_tokens','vouchers','announcements','expenses','facilities','property_facilities','audit_logs','settings') and not c.relrowsecurity), 'every marketplace table enforces RLS');

select * from finish();
rollback;
