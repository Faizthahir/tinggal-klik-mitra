-- Create a demo admin by replacing the UUID with an existing auth.users id.
-- Admin accounts are deliberately not seeded as plaintext credentials.
-- Demo user/owner accounts can be registered from the app in mock mode.
insert into public.profiles (id, email, full_name, role, is_super_admin)
select id, email, coalesce(raw_user_meta_data ->> 'full_name', 'Admin'), 'admin', true
from auth.users
where email = 'admin@tinggalklik.local'
on conflict (id) do update set role = 'admin', is_super_admin = true;
