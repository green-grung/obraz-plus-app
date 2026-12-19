begin;

create type public.season as enum ('spring', 'summer', 'autumn', 'winter');
create type public.occasion as enum (
    'casual', 'home', 'study', 'formal', 'date', 'sport', 'work', 'party'
);
create type public.app_locale as enum ('ru', 'en', 'kk');
create type public.job_kind as enum ('appearance', 'clothing_photo', 'outfit_generation', 'recommendations');
create type public.job_status as enum ('pending', 'processing', 'completed', 'failed', 'cancelled');
create type public.outfit_state as enum ('draft', 'candidate', 'saved');

create table public.users (
    id uuid primary key references auth.users (id) on delete cascade,
    name text not null check (btrim(name) <> ''),
    nickname text,
    avatar_key text,
    locale public.app_locale not null default 'ru',
    notifications_enabled boolean not null default true,
    created_at timestamptz not null default now()
);

create table public.appearance_profiles (
    user_id uuid primary key references public.users (id) on delete cascade,
    color_type text not null check (btrim(color_type) <> ''),
    kibbe_type text not null check (btrim(kibbe_type) <> ''),
    palette jsonb not null,
    silhouette_tips text,
    updated_at timestamptz not null default now(),
    check (
        jsonb_typeof(palette) = 'object'
        and palette ?& array['best', 'avoid']
        and jsonb_typeof(palette -> 'best') = 'array'
        and jsonb_typeof(palette -> 'avoid') = 'array'
    )
);

create table public.categories (
    id smallint primary key,
    code text not null unique
);

-- IDs 1–6 are already used by the Flutter client.
insert into public.categories (id, code) values
    (1, 'top'), (2, 'bottom'), (3, 'dress'), (4, 'shoes'),
    (5, 'accessory'), (6, 'outerwear'), (7, 'other');

create table public.clothing_items (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.users (id) on delete cascade,
    category_id smallint references public.categories (id),
    name text,
    image_key text not null check (btrim(image_key) <> ''),
    kind text,
    color_name text,
    color_hex text check (color_hex ~ '^#[0-9A-Fa-f]{6}$'),
    material text,
    brand text,
    size text,
    seasons public.season[] not null default '{}',
    style_tags text[] not null default '{}',
    note text,
    background_removed boolean not null default false,
    created_at timestamptz not null default now(),
    saved_at timestamptz,
    unique (user_id, id),
    check (
        saved_at is null
        or (category_id is not null and name is not null and btrim(name) <> '')
    )
);

create index clothing_items_wardrobe_idx
    on public.clothing_items (user_id, saved_at desc, id)
    where saved_at is not null;

create table public.processing_jobs (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.users (id) on delete cascade,
    kind public.job_kind not null,
    status public.job_status not null default 'pending',
    result jsonb,
    error text,
    created_at timestamptz not null default now(),
    finished_at timestamptz,
    unique (user_id, id, kind),
    check ((status = 'failed') = (error is not null)),
    check ((status = 'completed') = (result is not null)),
    check (
        case when kind = 'outfit_generation' and status = 'completed' then
            case when jsonb_typeof(result) = 'array' then jsonb_array_length(result) = 5
                else false
            end
        else true end
    ),
    check ((status in ('completed', 'failed', 'cancelled')) = (finished_at is not null))
);

create index processing_jobs_pending_idx
    on public.processing_jobs (created_at, id) where status = 'pending';

create table public.generation_requests (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.users (id) on delete cascade,
    job_id uuid not null unique,
    job_kind public.job_kind not null default 'outfit_generation'
        check (job_kind = 'outfit_generation'),
    occasion public.occasion not null,
    season public.season not null,
    created_at timestamptz not null default now(),
    unique (user_id, id),
    foreign key (user_id, job_id, job_kind)
        references public.processing_jobs (user_id, id, kind) on delete cascade
);

create table public.outfits (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.users (id) on delete cascade,
    request_id uuid,
    candidate_position smallint,
    state public.outfit_state not null default 'draft',
    name text not null check (btrim(name) <> ''),
    occasion public.occasion,
    seasons public.season[] not null default '{}',
    tags text[] not null default '{}',
    note text,
    explanation text,
    image_key text,
    preview_key text,
    favorite boolean not null default false,
    created_at timestamptz not null default now(),
    saved_at timestamptz,
    unique (user_id, id),
    unique (request_id, candidate_position),
    foreign key (user_id, request_id)
        references public.generation_requests (user_id, id),
    check (
        (request_id is null and candidate_position is null)
        or (
            request_id is not null
            and candidate_position is not null
            and candidate_position between 1 and 5
            and explanation is not null
            and btrim(explanation) <> ''
        )
    ),
    check (
        (state = 'candidate' and request_id is not null)
        or (state = 'draft' and request_id is null)
        or state = 'saved'
    ),
    check ((state = 'saved') = (saved_at is not null))
);

create index outfits_saved_idx
    on public.outfits (user_id, saved_at desc, id) where state = 'saved';

create table public.outfit_items (
    user_id uuid not null,
    outfit_id uuid not null,
    item_id uuid not null,
    position smallint not null check (position >= 0),
    primary key (outfit_id, item_id),
    unique (outfit_id, position),
    foreign key (user_id, outfit_id)
        references public.outfits (user_id, id) on delete cascade,
    foreign key (user_id, item_id)
        references public.clothing_items (user_id, id) on delete cascade
);

create index outfit_items_clothing_idx on public.outfit_items (user_id, item_id);

create table public.recommendations (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.users (id) on delete cascade,
    description text not null check (btrim(description) <> ''),
    reason text not null check (btrim(reason) <> ''),
    priority integer not null default 0 check (priority >= 0),
    created_at timestamptz not null default now()
);

create index recommendations_user_idx on public.recommendations (user_id, priority desc, id);

-- The mobile client goes through FastAPI. No direct PostgREST access.
alter table public.users enable row level security;
alter table public.appearance_profiles enable row level security;
alter table public.categories enable row level security;
alter table public.clothing_items enable row level security;
alter table public.processing_jobs enable row level security;
alter table public.generation_requests enable row level security;
alter table public.outfits enable row level security;
alter table public.outfit_items enable row level security;
alter table public.recommendations enable row level security;

revoke all on table public.users, public.appearance_profiles, public.categories,
    public.clothing_items, public.processing_jobs, public.generation_requests,
    public.outfits, public.outfit_items, public.recommendations
    from public, anon, authenticated;

grant select, insert, update, delete on table public.users, public.appearance_profiles,
    public.categories, public.clothing_items, public.processing_jobs,
    public.generation_requests, public.outfits, public.outfit_items, public.recommendations
    to service_role;

commit;
