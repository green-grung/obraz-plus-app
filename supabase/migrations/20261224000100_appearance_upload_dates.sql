alter table public.appearance_profiles
    add column if not exists color_photo_at timestamptz,
    add column if not exists kibbe_photo_at timestamptz;

-- Older jobs only have a combined snapshot. Recover dates when each result
-- first appeared or changed, ignoring seeded demonstration results.
with history as (
    select user_id, finished_at,
           result ->> 'color_type' as color_type,
           result ->> 'kibbe_type' as kibbe_type,
           lag(result ->> 'color_type') over by_upload as previous_color,
           lag(result ->> 'kibbe_type') over by_upload as previous_kibbe
    from public.processing_jobs
    where kind = 'appearance' and status = 'completed' and result ->> 'demo' = 'false'
    window by_upload as (partition by user_id order by finished_at, id)
), uploaded as (
    select user_id,
           max(finished_at) filter (
               where color_type is not null and color_type is distinct from previous_color
           ) as color_photo_at,
           max(finished_at) filter (
               where kibbe_type is not null and kibbe_type is distinct from previous_kibbe
           ) as kibbe_photo_at
    from history
    group by user_id
)
update public.appearance_profiles as profile
set color_photo_at = coalesce(profile.color_photo_at, uploaded.color_photo_at),
    kibbe_photo_at = coalesce(profile.kibbe_photo_at, uploaded.kibbe_photo_at)
from uploaded
where profile.user_id = uploaded.user_id;
