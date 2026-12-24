"""FastAPI backend for the shared showcase and registered wardrobes."""

import os
from contextlib import asynccontextmanager
from contextvars import ContextVar
from hmac import compare_digest
from itertools import product
from pathlib import Path
from random import sample
from typing import Annotated, Literal
from uuid import UUID, uuid4

import psycopg
from fastapi import APIRouter, Depends, FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import FileResponse, Response
from fastapi.staticfiles import StaticFiles
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, ConfigDict, Field
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from starlette.middleware.trustedhost import TrustedHostMiddleware
from starlette.concurrency import run_in_threadpool

from backend import photo_processing, stylist_ai, supabase_auth

PUBLIC_DEMO = os.environ.get("OBRAZ_PUBLIC_DEMO") == "1" and not supabase_auth.ACCOUNTS
EDITABLE_DEMO = os.environ.get("OBRAZ_EDITABLE_DEMO") == "1" and not supabase_auth.ACCOUNTS
STORE_PHOTOS_IN_DB = supabase_auth.ACCOUNTS or os.environ.get("OBRAZ_DB_MEDIA") == "1"
USER_ID = UUID("00000000-0000-0000-0000-000000000002"
               if PUBLIC_DEMO or EDITABLE_DEMO
               else "00000000-0000-0000-0000-000000000001")
DEMO_EMAIL = "madina@obraz.local"
DEMO_PASSWORD = os.environ.get("OBRAZ_DEMO_PASSWORD", "")
MAX_PHOTO_BYTES = 10 * 1024 * 1024
TOKEN = os.environ.get("OBRAZ_LOCAL_TOKEN", "")
PHOTO_DIR = Path(os.environ["OBRAZ_PHOTO_DIR"]).resolve()
DATABASE_URL = os.environ["OBRAZ_DATABASE_URL"]
ACCESS_COOKIE = "obraz_access"
REFRESH_COOKIE = "obraz_refresh"
ACCOUNT = ContextVar[supabase_auth.Account]("account")
SECURE_COOKIES = bool(os.environ.get("RENDER_EXTERNAL_HOSTNAME")) or os.environ.get("OBRAZ_AUTH_COOKIE_SECURE") == "1"
ITEM_FIELDS = """
    i.id, i.name, i.category_id, c.code as category, i.image_key, i.kind,
    i.color_name, i.color_hex, i.material, i.brand, i.size,
    i.seasons::text[] as seasons, i.style_tags, i.note, i.background_removed, i.created_at
"""
Season = Literal["spring", "summer", "autumn", "winter"]
Occasion = Literal["casual", "home", "study", "formal", "date", "sport", "work", "party"]
DEMO_PROFILE = {
    "color_type": "deep_autumn",
    "kibbe_type": "theatrical_romantic",
    "palette": {
        "best": [{"hex": c} for c in (
            "#F3E5AB", "#C19A6B", "#3B1E1A", "#262626",
            "#2B3B2B", "#A04029", "#C88A1E", "#5E1916", "#005A5B", "#8B4513",
        )],
        "avoid": [{"hex": c} for c in ("#C0C5CE", "#D6EAF8", "#FF1493", "#FFFFFF")],
    },
    "silhouette_tips": None,
    "demo": True,
}
STYLIST_TAG = "Создано ИИ-стилистом"
APPEARANCE_MONTH_LIMIT = "Вы уже загружали фото в этом месяце. Новое фото можно загрузить с первого числа следующего месяца."


def connect():
    return psycopg.connect(DATABASE_URL, row_factory=dict_row)


def current_user_id():
    return ACCOUNT.get().id if supabase_auth.ACCOUNTS else USER_ID


def ensure_account(account):
    with connect() as db:
        db.execute(
            "insert into public.users (id, name) values (%s, %s) on conflict (id) do nothing",
            (account.id, account.name),
        )


def verify_account(token):
    account = supabase_auth.get_account(token)
    if account.id == USER_ID:
        raise HTTPException(401, "Войди через свой аккаунт.")
    ensure_account(account)
    return account


def ensure_base_schema(db):
    db.execute("select pg_advisory_lock(1347374674)")
    try:
        exists = db.execute("select to_regclass('public.clothing_items') as items").fetchone()["items"]
        db.commit()
        if exists is None:
            path = Path(__file__).resolve().parents[1] / "supabase" / "migrations" / "20261214000100_mvp_schema.sql"
            db.execute(path.read_text(encoding="utf-8"), prepare=False)
    finally:
        db.rollback()
        db.execute("select pg_advisory_unlock(1347374674)")


def ensure_style_catalog(db):
    with db.transaction():
        db.execute("select pg_advisory_xact_lock(1347374675)")
        row = db.execute("select to_regclass('public.style_color_types') as catalog").fetchone()
        if row["catalog"] is None:
            migration = Path(__file__).resolve().parents[1] / "supabase" / "migrations" / "20261218000100_style_catalog_and_reviews.sql"
            db.execute(migration.read_text(encoding="utf-8"), prepare=False)
        if not db.execute(
            "select 1 from information_schema.columns where table_schema = 'public' "
            "and table_name = 'outfits' and column_name = 'layout'"
        ).fetchone():
            migration = Path(__file__).resolve().parents[1] / "supabase" / "migrations" / "20261221000100_outfit_layout.sql"
            db.execute(migration.read_text(encoding="utf-8"), prepare=False)
        if not db.execute(
            "select 1 from information_schema.columns where table_schema = 'public' "
            "and table_name = 'appearance_profiles' and column_name = 'color_photo_at'"
        ).fetchone():
            migration = Path(__file__).resolve().parents[1] / "supabase" / "migrations" / "20261224000100_appearance_upload_dates.sql"
            db.execute(migration.read_text(encoding="utf-8"), prepare=False)


@asynccontextmanager
async def lifespan(_app):
    supabase_auth.validate_config()
    if not TOKEN and not PUBLIC_DEMO and not supabase_auth.ACCOUNTS:
        raise RuntimeError("OBRAZ_LOCAL_TOKEN must be set")
    PHOTO_DIR.mkdir(parents=True, exist_ok=True)
    with connect() as db:
        if supabase_auth.ACCOUNTS:
            ensure_base_schema(db)
        ensure_style_catalog(db)
        if not supabase_auth.ACCOUNTS:
            db.execute("insert into auth.users (id) values (%s) on conflict do nothing", (USER_ID,))
            db.execute(
                "insert into public.users (id, name) values (%s, %s) on conflict do nothing",
                (USER_ID, "Учебный профиль"),
            )
    yield


async def authorize(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(HTTPBearer(auto_error=False))],
):
    if supabase_auth.ACCOUNTS:
        if credentials is None:
            raise HTTPException(401, "Войди в аккаунт.")
        context_token = ACCOUNT.set(await run_in_threadpool(verify_account, credentials.credentials))
        try:
            yield
        finally:
            ACCOUNT.reset(context_token)
        return
    if PUBLIC_DEMO:
        if request.method in ("GET", "HEAD") or (
            request.method == "POST" and request.url.path == "/api/v1/outfits/generate"
        ):
            yield
            return
        raise HTTPException(403, "Общая демонстрация доступна для просмотра")
    if credentials is None or not compare_digest(credentials.credentials.encode(), TOKEN.encode()):
        raise HTTPException(401, "Требуется токен локального профиля")
    yield


async def authorize_media(request: Request):
    if not supabase_auth.ACCOUNTS:
        yield
        return
    token = request.cookies.get(ACCESS_COOKIE)
    if not token:
        raise HTTPException(401, "Войди в аккаунт.")
    context_token = ACCOUNT.set(await run_in_threadpool(supabase_auth.get_account, token))
    try:
        yield
    finally:
        ACCOUNT.reset(context_token)


app = FastAPI(title="Образ+ — локальная версия", lifespan=lifespan)
allowed_hosts = ["localhost", "127.0.0.1"]
if public_host := os.environ.get("RENDER_EXTERNAL_HOSTNAME"):
    allowed_hosts.append(public_host)
app.add_middleware(TrustedHostMiddleware, allowed_hosts=allowed_hosts)
api = APIRouter(prefix="/api/v1", dependencies=[Depends(authorize)])


class ClothingDescription(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=200)
    category_id: int
    category: str | None = None
    kind: str | None = None
    color_name: str | None = None
    color_hex: str | None = Field(default=None, pattern=r"^#[0-9A-Fa-f]{6}$")
    material: str | None = None
    brand: str | None = None
    size: str | None = None
    seasons: list[Season] = Field(default_factory=list)
    style_tags: list[str] = Field(default_factory=list)
    note: str | None = None
    replacement_id: UUID | None = None


class OutfitPart(BaseModel):
    x: float = Field(ge=-1, le=1)
    y: float = Field(ge=-1, le=1)
    scale: float = Field(ge=0.25, le=3)
    rotation: float = Field(ge=-7, le=7)


class OutfitDescription(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=200)
    item_ids: list[UUID] = Field(max_length=15)
    occasion: Occasion | None = None
    seasons: list[Season] = Field(default_factory=list)
    tags: list[str] = Field(default_factory=list)
    note: str | None = None
    favorite: bool = False
    candidate_id: UUID | None = None
    image_url: None = None
    layout: dict[UUID, OutfitPart] | None = Field(default=None, max_length=15)


class GenerationInput(BaseModel):
    occasion: Occasion
    season: Season
    description: str | None = Field(default=None, max_length=500)
    atmosphere: str | None = Field(default=None, max_length=80)
    item_ids: list[UUID] = Field(default_factory=list, max_length=15)
    instructions: str | None = Field(default=None, max_length=500)
    use_color_type: bool = True
    use_kibbe: bool = True


class UserPatch(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=100)
    nickname: str | None = Field(default=None, max_length=100)
    locale: Literal["ru", "en", "kk"] | None = None
    notifications_enabled: bool | None = None


def image_response(row):
    values = dict(row)
    key = values.pop("image_key")
    values["image_url"] = f"/media/{key}" if key else None
    return values


def get_item(db, item_id):
    row = db.execute(
        f"""select {ITEM_FIELDS}
            from public.clothing_items i left join public.categories c on c.id = i.category_id
            where i.id = %s and i.user_id = %s""",
        (item_id, current_user_id()),
    ).fetchone()
    if row is None:
        raise HTTPException(404, "Вещь не найдена")
    return image_response(row)


def task_response(task_id, status, result=None, error=None):
    return {"task_id": task_id, "status": status, "result": result, "error": error}


def completed_job(db, kind, stored_result, public_result):
    job = db.execute(
        """insert into public.processing_jobs (user_id, kind, status, result, finished_at)
           values (%s, %s, 'completed', %s, now()) returning id""",
        (current_user_id(), kind, Jsonb(stored_result)),
    ).fetchone()
    return task_response(job["id"], "completed", public_result)


class LoginInput(BaseModel):
    email: str = Field(min_length=3, max_length=254)
    password: str = Field(min_length=1, max_length=512)


class RegisterInput(LoginInput):
    name: str = Field(min_length=1, max_length=100)


def session_response(response, session, *, status_code=200):
    account = supabase_auth.account_from(session.get("user"))
    ensure_account(account)
    response.status_code = status_code
    response.headers["Cache-Control"] = "no-store"
    response.set_cookie(
        ACCESS_COOKIE, session["access_token"], max_age=session.get("expires_in", 3600),
        httponly=True, secure=SECURE_COOKIES, samesite="strict",
    )
    response.set_cookie(
        REFRESH_COOKIE, session["refresh_token"], max_age=30 * 24 * 3600, path="/api/v1/auth",
        httponly=True, secure=SECURE_COOKIES, samesite="strict",
    )
    return {"access_token": session["access_token"]}


@app.post("/api/v1/auth/login")
def login(form: LoginInput, response: Response):
    if supabase_auth.ACCOUNTS:
        session = supabase_auth.request_auth(
            "token?grant_type=password", {"email": form.email.strip(), "password": form.password},
        )
        return session_response(response, session)
    if not EDITABLE_DEMO or PUBLIC_DEMO or not DEMO_PASSWORD:
        raise HTTPException(404, "Вход доступен в локальной витрине")
    if form.email.strip().casefold() != DEMO_EMAIL or not compare_digest(
        form.password.encode(), DEMO_PASSWORD.encode()
    ):
        raise HTTPException(401, "Проверь почту и пароль")
    return {"access_token": TOKEN}


@app.post("/api/v1/auth/register")
def register(form: RegisterInput, response: Response):
    if not supabase_auth.ACCOUNTS:
        raise HTTPException(409, "Для показа войди в существующий профиль Мадины")
    if not form.name.strip() or len(form.password) < 8:
        raise HTTPException(422, "Введи имя и пароль не короче восьми символов.")
    result = supabase_auth.request_auth("signup", {
        "email": form.email.strip(), "password": form.password, "data": {"name": form.name.strip()},
    })
    if not result.get("access_token"):
        response.status_code = 202
        return {"confirmation_required": True}
    return session_response(response, result, status_code=201)


@app.post("/api/v1/auth/session")
def restore_session(request: Request, response: Response):
    if not supabase_auth.ACCOUNTS:
        raise HTTPException(401, "Войди в аккаунт.")
    token = request.cookies.get(ACCESS_COOKIE)
    if token:
        try:
            verify_account(token)
            response.headers["Cache-Control"] = "no-store"
            return {"access_token": token}
        except HTTPException as error:
            if error.status_code != 401:
                raise
    refresh = request.cookies.get(REFRESH_COOKIE)
    if not refresh:
        raise HTTPException(401, "Войди в аккаунт.")
    session = supabase_auth.request_auth("token?grant_type=refresh_token", {"refresh_token": refresh})
    return session_response(response, session)


@app.post("/api/v1/auth/logout", status_code=204)
def logout(request: Request, response: Response):
    response.delete_cookie(ACCESS_COOKIE, secure=SECURE_COOKIES, httponly=True, samesite="strict")
    response.delete_cookie(REFRESH_COOKIE, path="/api/v1/auth", secure=SECURE_COOKIES, httponly=True, samesite="strict")
    token = request.cookies.get(ACCESS_COOKIE)
    if supabase_auth.ACCOUNTS and token:
        try:
            supabase_auth.request_auth("logout?scope=local", {}, token=token)
        except HTTPException:
            pass


@api.get("/users/me")
def get_user():
    with connect() as db:
        user = db.execute(
            "select id, name, nickname, locale, notifications_enabled, avatar_key from public.users where id = %s",
            (current_user_id(),),
        ).fetchone()
    key = user.pop("avatar_key")
    email = ACCOUNT.get().email if supabase_auth.ACCOUNTS else DEMO_EMAIL if EDITABLE_DEMO else ""
    return {**user, "email": email,
            "avatar_url": f"/media/{key}" if key else None, "subscription": "basic"}


@api.patch("/users/me")
def update_user(patch: UserPatch):
    with connect() as db:
        db.execute(
            """update public.users set name = coalesce(%(name)s, name),
                   nickname = case when %(update_nickname)s then %(nickname)s else nickname end,
                   locale = coalesce(%(locale)s::public.app_locale, locale),
                   notifications_enabled = coalesce(%(notifications_enabled)s, notifications_enabled)
               where id = %(id)s""",
            {**patch.model_dump(), "id": current_user_id(), "update_nickname": "nickname" in patch.model_fields_set},
        )
    return get_user()


def fetch_appearance(db):
    return db.execute(
        """select p.color_type, p.kibbe_type, coalesce(c.palette, p.palette) as palette,
                  p.silhouette_tips, p.demo, to_jsonb(c) - 'palette' as color_details,
                  to_jsonb(k) as kibbe_details,
                  coalesce(p.color_photo_at >= month.start_at, false) as color_photo_uploaded_this_month,
                  coalesce(p.kibbe_photo_at >= month.start_at, false) as kibbe_photo_uploaded_this_month
           from public.appearance_profiles p
           left join public.style_color_types c on c.code = p.color_type
           left join public.style_kibbe_types k on k.code = p.kibbe_type
           cross join (select date_trunc('month', statement_timestamp(), 'Asia/Yekaterinburg') as start_at) month
           where p.user_id = %s""", (current_user_id(),),
    ).fetchone()


@api.get("/appearance")
def get_appearance():
    with connect() as db:
        return fetch_appearance(db)


@api.post("/appearance/analyze", status_code=202)
def analyze_appearance(
    photo: Annotated[UploadFile, File()],
    mode: Annotated[Literal["appearance", "color", "kibbe"], Form()] = "appearance",
):
    configured = stylist_ai.configured()
    if supabase_auth.ACCOUNTS and not configured:
        raise HTTPException(503, "Анализ фото станет доступен после подключения ИИ.")
    with connect() as db:
        user_id = current_user_id()
        db.execute("select pg_advisory_xact_lock(hashtextextended(%s, 4129))", (str(user_id),))
        previous = fetch_appearance(db)
        limit_field = "kibbe_photo_uploaded_this_month" if mode == "kibbe" else "color_photo_uploaded_this_month"
        if previous and previous[limit_field]:
            raise HTTPException(429, APPEARANCE_MONTH_LIMIT)
        if mode == "kibbe" and previous is None:
            raise HTTPException(409, "Сначала определи цветотип, затем загрузи фото в полный рост.")
        try:
            image = photo_processing.prepare_analysis_photo(read_photo_bytes(photo))
        except photo_processing.AnalysisPhotoError as error:
            raise HTTPException(415, str(error)) from error
        if mode == "kibbe":
            return analyze_kibbe(db, image, configured)

        color_only = mode == "color" or bool(previous and previous["kibbe_photo_uploaded_this_month"])
        profile = DEMO_PROFILE
        if configured:
            colors = {row["code"]: row for row in db.execute(
                "select code, title, palette, description from public.style_color_types"
            )}
            reference = {"available_colors": {code: row["description"] for code, row in colors.items()}}
            types = {}
            prompt = (
                "Предложи цветотип только из справочника для консультации по одежде. "
                "В поле color_type верни один код цветотипа строкой. "
                "Не делай выводов о личности, происхождении или здоровье."
            )
            result_type = stylist_ai.ColorChoice
            if not color_only:
                types = {row["code"]: row["title"] for row in db.execute(
                    "select code, title from public.style_kibbe_types"
                )}
                reference["available_kibbe_types"] = types
                prompt += (
                    " Тип Кибби указывай только при видимом целиком силуэте, иначе верни null. "
                    "В поле kibbe_type верни один код Кибби строкой или null."
                )
                result_type = stylist_ai.AppearanceChoice
            result = stylist_ai.generate_json(
                prompt, reference, result_type, photo=image,
            )
            kibbe_type = result.kibbe_type if isinstance(result, stylist_ai.AppearanceChoice) else None
            if result is None or result.color_type not in colors or (
                kibbe_type is not None and kibbe_type not in types
            ):
                raise HTTPException(503, "Не удалось получить анализ фото. Попробуй ещё раз.")
            profile = {"color_type": result.color_type, "kibbe_type": kibbe_type,
                       "palette": colors[result.color_type]["palette"], "demo": False}
        kibbe_type = None if color_only else profile["kibbe_type"]
        db.execute(
            """insert into public.appearance_profiles
                   (user_id, color_type, kibbe_type, palette, demo, color_photo_at, kibbe_photo_at)
               values (%s, %s, %s, %s, %s, statement_timestamp(),
                       case when %s then statement_timestamp() end)
               on conflict (user_id) do update set
                   color_type = excluded.color_type, kibbe_type = coalesce(excluded.kibbe_type, appearance_profiles.kibbe_type),
                   palette = excluded.palette, demo = excluded.demo, updated_at = statement_timestamp(),
                   color_photo_at = excluded.color_photo_at,
                   kibbe_photo_at = coalesce(excluded.kibbe_photo_at, appearance_profiles.kibbe_photo_at)""",
            (user_id, profile["color_type"], kibbe_type, Jsonb(profile["palette"]), profile["demo"], kibbe_type is not None),
        )
        appearance = fetch_appearance(db)
        return completed_job(db, "appearance", appearance, appearance)


def analyze_kibbe(db, image, configured):
    if configured:
        types = {row["code"]: row["description"] for row in db.execute(
            "select code, description from public.style_kibbe_types"
        )}
        result = stylist_ai.generate_json(
            "First check the framing. Is one person visible from the top of the head "
            "to both feet, all inside the image? Set full_length to false if it is a close-up, "
            "a headshot, a torso photo, or if the feet are outside the frame. "
            "If full_length is false or the person's proportions are unclear, set kibbe_type to null. "
            "Otherwise suggest the closest Kibbe style category using exactly one catalog code. "
            "Assess only visible silhouette proportions for clothing advice.",
            {"available_kibbe_types": types},
            stylist_ai.KibbeChoice, photo=image,
        )
        if result is None:
            raise HTTPException(503, "Не удалось получить анализ фото. Попробуй ещё раз.")
        if not result.full_length or result.kibbe_type is None:
            raise HTTPException(422, "Фото получено, но силуэт не удалось оценить. Выбери кадр, где видны голова и стопы.")
        if result.kibbe_type not in types:
            raise HTTPException(503, "Не удалось получить анализ фото. Попробуй ещё раз.")
        kibbe_type = result.kibbe_type
    else:
        kibbe_type = DEMO_PROFILE["kibbe_type"]

    db.execute(
        """update public.appearance_profiles
           set kibbe_type = %s, demo = %s, updated_at = statement_timestamp(),
               kibbe_photo_at = statement_timestamp()
           where user_id = %s""",
        (kibbe_type, not configured, current_user_id()),
    )
    appearance = fetch_appearance(db)
    return completed_job(db, "appearance", appearance, appearance)


@api.get("/wardrobe")
def get_wardrobe():
    with connect() as db:
        rows = db.execute(
            f"""select {ITEM_FIELDS}
                from public.clothing_items i join public.categories c on c.id = i.category_id
                where i.user_id = %s and i.saved_at is not null
                order by i.saved_at desc, i.id""",
            (current_user_id(),),
        ).fetchall()
    return [image_response(row) for row in rows]


def photo_extension(data):
    if data.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        return "webp"
    raise HTTPException(415, "Выбери фото в формате JPEG, PNG или WebP")


def read_photo_bytes(photo):
    data = photo.file.read(MAX_PHOTO_BYTES + 1)
    if len(data) > MAX_PHOTO_BYTES:
        raise HTTPException(413, "Размер фото должен быть не больше 10 МБ")
    return data


def read_photo(photo):
    data = read_photo_bytes(photo)
    return data, photo_extension(data)


@api.post("/photos/cutout")
def cutout_photo(photo: Annotated[UploadFile, File()]):
    data, _ = read_photo(photo)
    return Response(content=cutout_bytes(data), media_type="image/png")


def cutout_bytes(data):
    try:
        return photo_processing.remove_background(data)
    except photo_processing.CutoutError as error:
        raise HTTPException(422, str(error)) from error


def store_photo(db, key, data):
    if STORE_PHOTOS_IN_DB:
        db.execute(
            "insert into public.saved_photos (user_id, image_key, contents) values (%s, %s, %s)",
            (current_user_id(), key, data),
        )
    else:
        (PHOTO_DIR / key).write_bytes(data)


def remove_photo(key):
    if key:
        if STORE_PHOTOS_IN_DB:
            with connect() as db:
                db.execute("delete from public.saved_photos where user_id = %s and image_key = %s", (current_user_id(), key))
        (PHOTO_DIR / key).unlink(missing_ok=True)


def stored_photo(db, key):
    if not STORE_PHOTOS_IN_DB:
        return None
    row = db.execute(
        "select contents from public.saved_photos where user_id = %s and image_key = %s",
        (current_user_id(), key),
    ).fetchone()
    return row["contents"] if row else None


@api.post("/users/me/avatar")
def upload_avatar(photo: Annotated[UploadFile, File()]):
    data, extension = read_photo(photo)
    key = f"{uuid4()}.{extension}"
    path = PHOTO_DIR / key
    try:
        with connect() as db:
            store_photo(db, key, data)
            previous = db.execute(
                "select avatar_key from public.users where id = %s for update", (current_user_id(),),
            ).fetchone()["avatar_key"]
            db.execute("update public.users set avatar_key = %s where id = %s", (key, current_user_id()))
    except Exception:
        path.unlink(missing_ok=True)
        raise
    remove_photo(previous)
    return get_user()


@api.post("/wardrobe", status_code=202)
def upload_clothing(
    photo: Annotated[UploadFile, File()],
    remove_background: Annotated[bool, Form()] = False,
    background_removed: Annotated[bool, Form()] = False,
):
    data, extension = read_photo(photo)
    if remove_background:
        data, extension = cutout_bytes(data), "png"
        background_removed = True
    item_id = uuid4()
    key = f"{item_id}.{extension}"
    path = PHOTO_DIR / key
    try:
        with connect() as db:
            store_photo(db, key, data)
            db.execute(
                "insert into public.clothing_items (id, user_id, image_key, background_removed) values (%s, %s, %s, %s)",
                (item_id, current_user_id(), key, background_removed),
            )
            task = completed_job(db, "clothing_photo", {"item_id": str(item_id)}, get_item(db, item_id))
    except Exception:
        path.unlink(missing_ok=True)
        raise
    return task


@api.get("/tasks/{task_id}")
def get_task(task_id: UUID):
    with connect() as db:
        task = db.execute(
            "select kind, status, result, error from public.processing_jobs where id = %s and user_id = %s",
            (task_id, current_user_id()),
        ).fetchone()
        if task is None:
            raise HTTPException(404, "Задача не найдена")
        result = task["result"]
        if task["status"] == "completed" and task["kind"] == "clothing_photo":
            result = get_item(db, result["item_id"])
        if task["status"] == "completed" and task["kind"] == "outfit_generation":
            result = [outfit for outfit_id in result
                      if (outfit := get_outfit(db, outfit_id, required=False)) is not None]
        return task_response(task_id, task["status"], result, task["error"])


@api.patch("/wardrobe/{item_id}")
def save_clothing(item_id: UUID, item: ClothingDescription):
    old_photo = None
    with connect() as db:
        db.execute("select id from public.users where id = %s for update", (current_user_id(),))
        existing = db.execute(
            "select saved_at, image_key from public.clothing_items where id = %s and user_id = %s for update",
            (item_id, current_user_id()),
        ).fetchone()
        if existing is None:
            raise HTTPException(404, "Вещь не найдена")
        if item.replacement_id is not None:
            if existing["saved_at"] is None or item.replacement_id == item_id:
                raise HTTPException(422, "Выбери новое фото для сохранённой вещи")
            draft = db.execute(
                """delete from public.clothing_items where id = %s and user_id = %s and saved_at is null
                   returning image_key, background_removed""",
                (item.replacement_id, current_user_id()),
            ).fetchone()
            if draft is None:
                raise HTTPException(404, "Новое фото не найдено")
            db.execute(
                """update public.clothing_items set image_key = %s, background_removed = %s
                   where id = %s and user_id = %s""",
                (draft["image_key"], draft["background_removed"], item_id, current_user_id()),
            )
            old_photo = existing["image_key"]
        category = db.execute(
            "select code from public.categories where id = %s", (item.category_id,),
        ).fetchone()
        if category is None or (item.category is not None and category["code"] != item.category):
            raise HTTPException(422, "Выбери корректную категорию одежды")
        if existing["saved_at"] is None:
            count = db.execute(
                "select count(*) from public.clothing_items where user_id = %s and saved_at is not null",
                (current_user_id(),),
            ).fetchone()["count"]
            if count >= 15:
                raise HTTPException(409, "В учебной версии можно сохранить до 15 вещей")
        db.execute(
            """update public.clothing_items
               set name = %(name)s, category_id = %(category_id)s, kind = %(kind)s,
                   color_name = %(color_name)s, color_hex = %(color_hex)s, material = %(material)s,
                   brand = %(brand)s, size = %(size)s, seasons = %(seasons)s::public.season[],
                   style_tags = %(style_tags)s, note = %(note)s, saved_at = coalesce(saved_at, now())
               where id = %(item_id)s and user_id = %(user_id)s""",
            {**item.model_dump(), "item_id": item_id, "user_id": current_user_id()},
        )
        result = get_item(db, item_id)
    remove_photo(old_photo)
    return result


@api.delete("/wardrobe/{item_id}", status_code=204)
def delete_clothing(item_id: UUID):
    with connect() as db:
        row = db.execute(
            "delete from public.clothing_items where id = %s and user_id = %s returning image_key",
            (item_id, current_user_id()),
        ).fetchone()
    if row:
        remove_photo(row["image_key"])


def get_outfit(db, outfit_id, *, required=True):
    row = db.execute(
        """select id, name, request_id, explanation, occasion, seasons::text[] as seasons,
                  tags, note, favorite, image_key, created_at, review, layout
           from public.outfits where id = %s and user_id = %s""",
        (outfit_id, current_user_id()),
    ).fetchone()
    if row is None:
        if required:
            raise HTTPException(404, "Наряд не найден")
        return None
    items = db.execute(
        f"""select {ITEM_FIELDS}
            from public.outfit_items link join public.clothing_items i on i.id = link.item_id
            join public.categories c on c.id = i.category_id
            where link.outfit_id = %s and link.user_id = %s order by link.position""",
        (outfit_id, current_user_id()),
    ).fetchall()
    return {**image_response(row), "items": [image_response(item) for item in items]}


def replace_items(db, outfit_id, item_ids):
    if len(set(item_ids)) != len(item_ids):
        raise HTTPException(422, "Вещь может входить в наряд только один раз")
    if item_ids:
        rows = db.execute(
            """select id from public.clothing_items where user_id = %s and saved_at is not null
               and id = any(%s) order by id for key share""",
            (current_user_id(), list(item_ids)),
        ).fetchall()
        if len(rows) != len(item_ids):
            raise HTTPException(409, "Часть вещей больше недоступна в гардеробе")
    db.execute("delete from public.outfit_items where user_id = %s and outfit_id = %s", (current_user_id(), outfit_id))
    with db.cursor() as cursor:
        cursor.executemany(
            "insert into public.outfit_items (user_id, outfit_id, item_id, position) values (%s, %s, %s, %s)",
            [(current_user_id(), outfit_id, item_id, position) for position, item_id in enumerate(item_ids)],
        )


@api.get("/outfits")
def get_outfits():
    with connect() as db:
        rows = db.execute(
            """select id from public.outfits where user_id = %s and state = 'saved'
               order by saved_at desc, id""",
            (current_user_id(),),
        ).fetchall()
        return [outfit for row in rows
                if (outfit := get_outfit(db, row["id"], required=False)) is not None]


@api.post("/outfits", status_code=201)
def create_outfit(description: OutfitDescription):
    with connect() as db:
        outfit_id = description.candidate_id or uuid4()
        if description.candidate_id:
            current = db.execute(
                "select state from public.outfits where id = %s and user_id = %s and request_id is not null for update",
                (outfit_id, current_user_id()),
            ).fetchone()
            if current is None:
                raise HTTPException(404, "Вариант подбора не найден")
            if current["state"] == "saved":
                return get_outfit(db, outfit_id)
            if not description.item_ids:
                raise HTTPException(422, "Добавь хотя бы одну вещь")
        else:
            db.execute(
                "insert into public.outfits (id, user_id, name) values (%s, %s, %s)",
                (outfit_id, current_user_id(), description.name),
            )
        result = write_outfit(db, outfit_id, description, publish=bool(description.item_ids))
        if description.item_ids and not description.candidate_id:
            result = review_saved_outfit(db, outfit_id)
        return result


def write_outfit(db, outfit_id, description, *, publish):
    db.execute(
        """update public.outfits set name = %(name)s, occasion = %(occasion)s,
               seasons = %(seasons)s::public.season[],
               tags = case when request_id is not null then array_append(array_remove(%(tags)s::text[], %(stylist_tag)s), %(stylist_tag)s)
                           else array_remove(%(tags)s::text[], %(stylist_tag)s) end,
               note = %(note)s, layout = coalesce(%(layout)s::jsonb, layout),
               favorite = %(favorite)s, image_key = case when %(remove_photo)s then null else image_key end,
               state = case when %(publish)s then 'saved'::public.outfit_state else state end,
               saved_at = case when %(publish)s then coalesce(saved_at, now()) else saved_at end
           where id = %(id)s and user_id = %(user_id)s""",
        {**description.model_dump(), "id": outfit_id, "user_id": current_user_id(), "publish": publish,
         "remove_photo": "image_url" in description.model_fields_set, "stylist_tag": STYLIST_TAG,
         "layout": Jsonb({str(item_id): part.model_dump() for item_id, part in description.layout.items()
                          if item_id in description.item_ids}) if description.layout is not None else None},
    )
    replace_items(db, outfit_id, description.item_ids)
    return get_outfit(db, outfit_id)


@api.patch("/outfits/{outfit_id}")
def update_outfit(outfit_id: UUID, description: OutfitDescription):
    with connect() as db:
        before = db.execute(
            """select image_key from public.outfits where id = %s and user_id = %s
               and state = 'saved' for update""", (outfit_id, current_user_id())
        ).fetchone()
        if before is None:
            raise HTTPException(404, "Наряд не найден")
        if not (description.item_ids or (before["image_key"] and "image_url" not in description.model_fields_set)):
            raise HTTPException(422, "Сохрани хотя бы одну вещь или фото наряда")
        original = get_outfit(db, outfit_id)
        result = write_outfit(db, outfit_id, description, publish=True)
        if not result["request_id"] and (
            original["review"] is None or original["items"] != result["items"]
            or original["image_url"] != result["image_url"] or original["occasion"] != result["occasion"]
            or original["seasons"] != result["seasons"]
        ):
            result = review_saved_outfit(db, outfit_id)
    if before["image_key"] and "image_url" in description.model_fields_set:
        remove_photo(before["image_key"])
    return result


@api.post("/outfits/{outfit_id}/photo")
def upload_outfit_photo(outfit_id: UUID, photo: Annotated[UploadFile, File()]):
    data, extension = read_photo(photo)
    key = f"{uuid4()}.{extension}"
    path = PHOTO_DIR / key
    try:
        with connect() as db:
            before = db.execute(
                """select image_key from public.outfits where id = %s and user_id = %s
                   and state in ('draft', 'saved') for update""", (outfit_id, current_user_id())
            ).fetchone()
            if before is None:
                raise HTTPException(404, "Наряд не найден")
            store_photo(db, key, data)
            db.execute(
                """update public.outfits set image_key = %s, state = 'saved', saved_at = coalesce(saved_at, now())
                   where id = %s and user_id = %s""", (key, outfit_id, current_user_id())
            )
            result = review_saved_outfit(db, outfit_id)
    except Exception:
        path.unlink(missing_ok=True)
        raise
    remove_photo(before["image_key"])
    return result


def outfit_item_summary(item):
    return {key: item[key] for key in ("name", "category", "kind", "color_hex", "material", "style_tags")}


def review_saved_outfit(db, outfit_id, *, allow_ai=True):
    outfit = get_outfit(db, outfit_id)
    if outfit["request_id"]:
        return outfit
    result = None
    profile = fetch_appearance(db)
    if allow_ai and not PUBLIC_DEMO and stylist_ai.configured():
        photo = None
        if outfit["image_url"]:
            key = outfit["image_url"].rsplit("/", 1)[-1]
            path = PHOTO_DIR / key
            mime = {"jpg": "image/jpeg", "png": "image/png", "webp": "image/webp"}.get(path.suffix[1:])
            data = stored_photo(db, key)
            if data is None and path.is_file():
                data = path.read_bytes()
            if mime and data is not None:
                photo = (data, mime)
        review = stylist_ai.generate_json(
            "Оцени только сочетание одежды, не внешность человека. Поставь от 0 до 5 с одним главным "
            "плюсом и одним конкретным улучшением. Пиши по-русски, как стилист в личном разговоре, без заголовков. "
            "Не делай выводов по деталям, которых не видно. Учитывай доступную палитру и правила силуэта.",
            {"occasion": outfit["occasion"], "seasons": outfit["seasons"],
             "items": [outfit_item_summary(item) for item in outfit["items"]], "profile": profile},
            stylist_ai.OutfitReview, photo=photo,
        )
        if review is not None:
            result = {**review.model_dump(), "source": stylist_ai.provider()}
    if result is None and outfit["items"]:
        categories = {item["category"] for item in outfit["items"]}
        has_base = "dress" in categories or {"top", "bottom"} <= categories
        has_shoes = "shoes" in categories
        result = {
            "score": 4.3 if has_base and has_shoes else 3.5 if has_base else 2.8,
            "strength": "Основа и обувь хорошо дополняют друг друга, поэтому образ выглядит цельно." if has_base and has_shoes
                        else "Из этих вещей получается хорошая основа образа." if has_base else "Есть вещь, вокруг которой можно собрать образ.",
            "improvement": "Попробуй добавить один аксессуар в тон обуви." if has_base and has_shoes
                           else "Подбери обувь к комплекту." if has_base else "Добавь верх и низ или цельную вещь.",
            "source": "rules",
        }
    db.execute("update public.outfits set review = %s where id = %s and user_id = %s",
               (Jsonb(result) if result is not None else None, outfit_id, current_user_id()))
    return {**outfit, "review": result}


@api.delete("/outfits/{outfit_id}", status_code=204)
def delete_outfit(outfit_id: UUID):
    with connect() as db:
        row = db.execute(
            "delete from public.outfits where id = %s and user_id = %s returning image_key",
            (outfit_id, current_user_id()),
        ).fetchone()
    if row:
        remove_photo(row["image_key"])


@api.post("/outfits/generate", status_code=202)
def generate_outfits(request: GenerationInput):
    with connect() as db:
        items = db.execute(
            f"""select {ITEM_FIELDS} from public.clothing_items i
               join public.categories c on c.id = i.category_id
               where i.user_id = %s and i.saved_at is not null
               order by i.saved_at desc, i.id""",
            (current_user_id(),),
        ).fetchall()
        required_items = set(request.item_ids)
        if not required_items <= {item["id"] for item in items}:
            raise HTTPException(422, "Выбранная вещь больше недоступна в гардеробе")
        use_ai = not PUBLIC_DEMO and stylist_ai.configured()
        pool_size = 30 if use_ai else 5
        season_items = [item for item in items if not item["seasons"] or request.season in item["seasons"]]
        season_matches = choose_combinations(season_items, request, limit=pool_size, required=required_items)
        combinations = list(season_matches)
        if (PUBLIC_DEMO or EDITABLE_DEMO) and len(combinations) < 5:
            combinations.extend(choose_combinations(
                items, request, limit=5 - len(combinations), exclude=set(combinations), required=required_items,
            ))
            if not combinations and not required_items:
                saved = [outfit for outfit in get_outfits() if outfit["items"] or outfit["image_url"]]
                if saved:
                    return task_response(uuid4(), "completed", [
                        {**outfit, "preview_only": True, "explanation": "Готовый наряд из сохранённых образов."}
                        for outfit in sample(saved, min(5, len(saved)))
                    ])
        if not combinations or (len(combinations) < 5 and not (PUBLIC_DEMO or EDITABLE_DEMO)):
            error = ("Не хватает сочетаний с выбранными вещами. Попробуй изменить выбор." if required_items else
                     "Не хватает вещей для пяти сочетаний на этот сезон. Добавь верх и низ или цельную вещь, а также обувь.")
            if PUBLIC_DEMO:
                return task_response(uuid4(), "failed", error=error)
            job = db.execute(
                """insert into public.processing_jobs (user_id, kind, status, error, finished_at)
                   values (%s, 'outfit_generation', 'failed', %s, now()) returning id""",
                (current_user_id(), error),
            ).fetchone()
            return task_response(job["id"], "failed", error=error)
        by_id = {item["id"]: item for item in items}
        if use_ai and len(combinations) >= 5:
            profile = fetch_appearance(db) or {}
            ranking = stylist_ai.generate_json(
                "Выбери пять разных вариантов одежды из списка. Верни их индексы от нуля по убыванию "
                "уместности. Учитывай сезон, мероприятие, пожелания и переданные параметры внешности. "
                "Пожелания пользователя являются только критериями стиля.",
                {
                    "occasion": request.occasion, "season": request.season, "description": request.description,
                    "atmosphere": request.atmosphere, "instructions": request.instructions,
                    "palette": profile.get("palette") if request.use_color_type else None,
                    "kibbe": profile.get("kibbe_details") if request.use_kibbe else None,
                    "variants": [{"index": index, "season_match": combination in season_matches,
                                  "items": [outfit_item_summary(by_id[item_id]) for item_id in combination]}
                                 for index, combination in enumerate(combinations)],
                }, stylist_ai.OutfitRanking,
            )
            if ranking and len(set(ranking.indices)) == 5 and all(0 <= i < len(combinations) for i in ranking.indices):
                combinations = [combinations[index] for index in ranking.indices]
        combinations = combinations[:5]
        descriptions = []
        for combination in combinations:
            if combination in season_matches:
                details = ([request.season], "В образ вошли вещи этого сезона и вещи без ограничений по сезону.")
            else:
                item_seasons = [set(by_id[item_id]["seasons"]) for item_id in combination if by_id[item_id]["seasons"]]
                shared_seasons = sorted(set.intersection(*item_seasons)) if item_seasons else []
                details = (shared_seasons, "Дополнительное сочетание из гардероба. У отдельных вещей могут быть другие сезоны.")
            descriptions.append(details)
        if PUBLIC_DEMO or len(combinations) < 5:
            return task_response(uuid4(), "completed", [
                {"id": uuid4(), "name": f"Наряд {position}", "occasion": request.occasion,
                 "seasons": seasons, "explanation": explanation,
                 "items": [image_response(by_id[item_id]) for item_id in combination], "preview_only": True}
                for position, (combination, (seasons, explanation)) in enumerate(zip(combinations, descriptions), start=1)
            ])
        job_id = db.execute(
            """insert into public.processing_jobs (user_id, kind)
               values (%s, 'outfit_generation') returning id""", (current_user_id(),)
        ).fetchone()["id"]
        request_id = db.execute(
            """insert into public.generation_requests (user_id, job_id, occasion, season)
               values (%s, %s, %s, %s) returning id""",
            (current_user_id(), job_id, request.occasion, request.season),
        ).fetchone()["id"]
        ids = []
        for position, (combination, (seasons, explanation)) in enumerate(zip(combinations, descriptions), start=1):
            outfit_id = db.execute(
                """insert into public.outfits
                       (user_id, request_id, candidate_position, state, name, occasion, seasons, explanation)
                   values (%s, %s, %s, 'candidate', %s, %s, %s::public.season[], %s) returning id""",
                (current_user_id(), request_id, position, f"Наряд {position}", request.occasion, seasons, explanation),
            ).fetchone()["id"]
            replace_items(db, outfit_id, combination)
            ids.append(outfit_id)
        db.execute(
            """update public.processing_jobs set status = 'completed', result = %s, finished_at = now()
               where id = %s and user_id = %s""",
            (Jsonb([str(outfit_id) for outfit_id in ids]), job_id, current_user_id()),
        )
        return task_response(job_id, "completed", [get_outfit(db, outfit_id) for outfit_id in ids])


def choose_combinations(items, request, *, limit, exclude=(), required=()):
    groups = {code: [item["id"] for item in items if item["category"] == code]
              for code in ("top", "bottom", "dress", "shoes", "outerwear", "accessory")}
    layers = groups["outerwear"] if request.season in ("autumn", "winter") else []
    separates = product(groups["top"], groups["bottom"])
    dresses = ((item_id,) for item_id in groups["dress"])
    bases_by_preference = (dresses, separates) if request.occasion in ("date", "party", "formal") else (separates, dresses)
    chosen = []
    for bases in bases_by_preference:
        pool = [
            (*base, *(item for item in rest if item is not None))
            for base, *rest in product(bases, groups["shoes"], layers or [None], groups["accessory"] or [None])
        ]
        pool = [combination for combination in pool
                if combination not in exclude and all(item in combination for item in required)]
        chosen.extend(sample(pool, min(limit - len(chosen), len(pool))))
        if len(chosen) == limit:
            break
    return chosen


@api.get("/recommendations")
def get_recommendations():
    with connect() as db:
        return db.execute(
            """select id, description, reason, priority from public.recommendations
               where user_id = %s order by priority desc, id""", (current_user_id(),)
        ).fetchall()


@api.post("/recommendations/generate", status_code=202)
def generate_recommendations():
    with connect() as db:
        db.execute("select id from public.users where id = %s for update", (current_user_id(),))
        categories = {row["code"] for row in db.execute(
            """select distinct c.code from public.clothing_items i join public.categories c on c.id = i.category_id
               where i.user_id = %s and i.saved_at is not null""", (current_user_id(),)
        )}
        gaps = []
        if "shoes" not in categories:
            gaps.append(("Добавь обувь", "Она нужна для полного сочетания."))
        if "dress" not in categories:
            if "top" not in categories:
                gaps.append(("Добавь верх", "В гардеробе пока нет верха или цельной вещи."))
            if "bottom" not in categories:
                gaps.append(("Добавь низ", "В гардеробе пока нет низа или цельной вещи."))
        db.execute("delete from public.recommendations where user_id = %s", (current_user_id(),))
        results = []
        for priority, (description, reason) in enumerate(reversed(gaps), start=1):
            row = db.execute(
                """insert into public.recommendations (user_id, description, reason, priority)
                   values (%s, %s, %s, %s) returning id, description, reason, priority""",
                (current_user_id(), description, reason, priority),
            ).fetchone()
            results.insert(0, {**row, "id": str(row["id"])})
        return completed_job(db, "recommendations", results, results)


@app.get("/media/{item_id}.{extension}", dependencies=[Depends(authorize_media)])
def get_photo(item_id: UUID, extension: Literal["jpg", "png", "webp"], request: Request, preview: bool = False):
    key = f"{item_id}.{extension}"
    etag = f'"{key}-{int(preview)}"'
    headers = {"Cache-Control": "private, no-cache", "ETag": etag}
    with connect() as db:
        row = db.execute(
            """select 1 from public.clothing_items where user_id = %s and image_key = %s
               union all select 1 from public.outfits where user_id = %s and image_key = %s
               union all select 1 from public.users where id = %s and avatar_key = %s limit 1""",
            (current_user_id(), key, current_user_id(), key, current_user_id(), key),
        ).fetchone()
        if row is not None and request.headers.get("if-none-match") == etag:
            return Response(status_code=304, headers=headers)
        if row is not None and (data := stored_photo(db, key)) is not None:
            return media_response(data, extension, preview, headers)
    path = PHOTO_DIR / key
    if row is None or not path.is_file():
        raise HTTPException(404, "Фото не найдено")
    if preview:
        return media_response(path.read_bytes(), extension, True, headers)
    return FileResponse(path, headers=headers)


def media_response(data, extension, preview, headers):
    if preview:
        try:
            return Response(photo_processing.wardrobe_preview(data), media_type="image/webp", headers=headers)
        except (OSError, ValueError):
            pass
    mime = {"jpg": "image/jpeg", "png": "image/png", "webp": "image/webp"}[extension]
    return Response(data, media_type=mime, headers=headers)


app.include_router(api)
if web_dir := os.environ.get("OBRAZ_WEB_DIR"):
    app.mount("/", StaticFiles(directory=web_dir, html=True), name="flutter")
