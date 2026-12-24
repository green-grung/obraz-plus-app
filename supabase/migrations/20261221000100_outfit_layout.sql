alter table public.outfits
    add column if not exists layout jsonb not null default '{}'::jsonb
    check (jsonb_typeof(layout) = 'object');
