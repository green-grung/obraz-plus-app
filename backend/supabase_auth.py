"""Small server-side client for the Supabase Auth HTTP API."""

import json
import os
from dataclasses import dataclass
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen
from uuid import UUID

from fastapi import HTTPException

URL = os.environ.get("SUPABASE_URL", "").rstrip("/")
KEY = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
ACCOUNTS = bool(URL and KEY)


@dataclass(frozen=True)
class Account:
    id: UUID
    email: str
    name: str


def validate_config():
    if bool(URL) != bool(KEY):
        raise RuntimeError("Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY together")
    if ACCOUNTS:
        parsed = urlsplit(URL)
        if not parsed.hostname or (
            parsed.scheme != "https" and parsed.hostname not in ("localhost", "127.0.0.1")
        ):
            raise RuntimeError("Supabase Auth requires HTTPS")


def request_auth(path, body=None, *, token=None):
    headers = {"apikey": KEY, "Accept": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    raw = None
    if body is not None:
        raw = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    request = Request(f"{URL}/auth/v1/{path}", data=raw, headers=headers)
    try:
        with urlopen(request, timeout=8) as response:
            return {} if response.status == 204 else json.load(response)
    except HTTPError as error:
        if error.code == 429:
            raise HTTPException(429, "Слишком много попыток. Попробуй немного позже.") from error
        if error.code < 500:
            try:
                payload = json.load(error)
                code = payload.get("error_code") or payload.get("code")
            except (ValueError, AttributeError):
                code = None
            if code == "email_not_confirmed":
                raise HTTPException(401, "Подтверди почту по ссылке из письма и войди снова.") from error
            if code in ("weak_password", "email_address_invalid"):
                raise HTTPException(422, "Проверь почту и выбери более надёжный пароль.") from error
            if path == "signup":
                raise HTTPException(400, "Не удалось создать аккаунт. Проверь почту и пароль.") from error
            raise HTTPException(401, "Проверь почту и пароль или войди заново.") from error
        raise HTTPException(503, "Сервис входа временно недоступен.") from error
    except (URLError, OSError, ValueError) as error:
        raise HTTPException(503, "Сервис входа временно недоступен.") from error


def account_from(data):
    try:
        user_id = UUID(data["id"])
    except (KeyError, TypeError, ValueError, AttributeError) as error:
        raise HTTPException(401, "Не удалось проверить аккаунт.") from error
    email = str(data.get("email") or "")
    metadata = data.get("user_metadata") or {}
    name = metadata.get("name")
    if not isinstance(name, str) or not name.strip():
        name = email.partition("@")[0] or "Пользователь"
    return Account(user_id, email, name.strip()[:100])


def get_account(token):
    return account_from(request_auth("user", token=token))
