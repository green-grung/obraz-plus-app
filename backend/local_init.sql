-- Compatibility objects for the shared migration on a fresh local PostgreSQL database.
create schema auth;
create table auth.users (id uuid primary key);

do $$
begin
    if not exists (select from pg_roles where rolname = 'anon') then
        create role anon;
    end if;
    if not exists (select from pg_roles where rolname = 'authenticated') then
        create role authenticated;
    end if;
    if not exists (select from pg_roles where rolname = 'service_role') then
        create role service_role;
    end if;
end
$$;
