"""Populate the separate PostgreSQL database for the showcase."""

from pathlib import Path
from uuid import UUID, uuid5

from psycopg.types.json import Jsonb

from backend.local_app import (
    DEMO_PROFILE, EDITABLE_DEMO, PHOTO_DIR, PUBLIC_DEMO, USER_ID,
    connect, ensure_style_catalog, review_saved_outfit,
)

ROOT = Path(__file__).resolve().parents[1]
ITEMS = (
    ("olive-top", "Оливковый лонгслив", 1, "Лонгслив", "Оливковый", "#72774F"),
    ("cream-knit", "Кремовый джемпер", 1, "Джемпер", "Молочный", "#E6D6BB"),
    ("burgundy-blouse", "Бордовая блузка", 1, "Блузка", "Бордовый", "#713342"),
    ("charcoal-top", "Графитовая водолазка", 1, "Водолазка", "Графитовый", "#444347"),
    ("beige-cardigan", "Бежевый кардиган", 1, "Кардиган", "Бежевый", "#B59B7E"),
    ("navy-shirt", "Тёмно-синяя рубашка", 1, "Рубашка", "Тёмно-синий", "#303A53"),
    ("dark-jeans", "Прямые тёмные джинсы", 2, "Джинсы", "Джинсовый", "#3B5272"),
    ("cream-sneakers", "Светлые кроссовки", 4, "Кроссовки", "Молочный", "#EBDEC9"),
)
SEASONS = ["spring", "autumn"]
EXTRA_ITEMS = (
    ("sage-tank", "Шалфейная майка", 1, "Топ", "Шалфейный", "#A1A78C", ["summer"]),
    ("linen-shorts", "Льняные шорты", 2, "Шорты", "Бежевый", "#CDBD9E", ["summer"]),
    ("white-sandals", "Светлые сандалии", 4, "Сандалии", "Молочный", "#EBE5D9", ["summer"]),
    ("plum-knit", "Сливовый свитер", 1, "Джемпер", "Сливовый", "#5E354D", ["winter"]),
    ("wool-trousers", "Шерстяные брюки", 2, "Брюки", "Графитовый", "#454346", ["winter"]),
    ("shearling-boots", "Ботинки с мехом", 4, "Ботинки", "Коричневый", "#71523E", ["winter"]),
)
MORE_SEASONS = {
    "olive-top": ["summer"],
    "cream-knit": ["winter"],
    "charcoal-top": ["winter"],
    "navy-shirt": ["summer"],
    "dark-jeans": ["summer", "winter"],
    "cream-sneakers": ["summer"],
}


def demo_id(key: str) -> UUID:
    return uuid5(USER_ID, key)


def photo_key(key: str) -> str:
    return f"{demo_id(key)}.jpg"


def main() -> None:
    if not (PUBLIC_DEMO or EDITABLE_DEMO):
        raise RuntimeError("This seed is only for the showcase")

    with connect() as db:
        db.execute("select pg_advisory_lock(1347374674)")
        schema = db.execute("select to_regclass('public.clothing_items') as items").fetchone()
        db.commit()
        if schema["items"] is None:
            migration = ROOT / "supabase" / "migrations" / "20261214000100_mvp_schema.sql"
            db.execute(migration.read_text(encoding="utf-8"), prepare=False)
        ensure_style_catalog(db)
        already_seeded = db.execute("select 1 from public.users where id = %s", (USER_ID,)).fetchone()
        baseline = () if already_seeded and EDITABLE_DEMO else ITEMS
        rows = [(*item, SEASONS) for item in baseline] + list(EXTRA_ITEMS)
        PHOTO_DIR.mkdir(parents=True, exist_ok=True)
        keys = [item[0] for item in rows]
        if baseline:
            keys.append("portrait")
        for key in keys:
            source = ROOT / "backend" / "demo_assets" / f"{key}.jpg"
            (PHOTO_DIR / photo_key(key)).write_bytes(source.read_bytes())
        db.execute("insert into auth.users (id) values (%s) on conflict do nothing", (USER_ID,))
        db.execute(
            """insert into public.users (id, name, avatar_key)
               values (%s, 'Мадина', %s) on conflict (id) do nothing""",
            (USER_ID, photo_key("portrait")),
        )
        db.execute(
            """insert into public.appearance_profiles (user_id, color_type, kibbe_type, palette)
               values (%s, %s, %s, %s) on conflict (user_id) do nothing""",
            (USER_ID, DEMO_PROFILE["color_type"], DEMO_PROFILE["kibbe_type"], Jsonb(DEMO_PROFILE["palette"])),
        )
        for key, name, category, kind, color, hex_code, seasons in rows:
            db.execute(
                """insert into public.clothing_items
                       (id, user_id, name, category_id, kind, color_name, color_hex, seasons, image_key, saved_at)
                   values (%s, %s, %s, %s, %s, %s, %s, %s::public.season[], %s, now())
                   on conflict (id) do nothing""",
                (demo_id(key), USER_ID, name, category, kind, color, hex_code, seasons, photo_key(key)),
            )
        for key, extra in MORE_SEASONS.items():
            db.execute(
                """update public.clothing_items set seasons = %s::public.season[]
                   where id = %s and user_id = %s and seasons = %s::public.season[]""",
                (SEASONS + extra, demo_id(key), USER_ID, SEASONS),
            )
        outfits = (
            ("outfit-work", "navy-shirt", "Работа в офисе", "work"),
            ("outfit-casual", "olive-top", "На каждый день", "casual"),
            ("outfit-date", "burgundy-blouse", "Свидание", "date"),
        )
        for key, top, label, occasion in outfits if baseline else ():
            db.execute(
                """insert into public.outfits (id, user_id, name, occasion, seasons, state, saved_at)
                   values (%s, %s, %s, %s, %s::public.season[], 'saved', now())
                   on conflict (id) do nothing""",
                (demo_id(key), USER_ID, label, occasion, SEASONS),
            )
            for position, item_key in enumerate((top, "dark-jeans", "cream-sneakers")):
                db.execute(
                    """insert into public.outfit_items (user_id, outfit_id, item_id, position)
                       values (%s, %s, %s, %s) on conflict do nothing""",
                    (USER_ID, demo_id(key), demo_id(item_key), position),
                )
        existing_outfits = db.execute(
            """select id from public.outfits where user_id = %s and request_id is null
               and state = 'saved' and review is null and id = any(%s)""",
            (USER_ID, [demo_id(key) for key, *_ in outfits]),
        ).fetchall()
        for outfit in existing_outfits:
            review_saved_outfit(db, outfit["id"], allow_ai=False)


if __name__ == "__main__":
    main()
