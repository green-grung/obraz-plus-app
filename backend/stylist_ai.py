"""Model calls for appearance analysis, outfit ranking and outfit reviews."""

import base64
import json
import logging
import os
import re
from typing import TypeVar
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlsplit
from urllib.request import Request, urlopen

from pydantic import BaseModel, ConfigDict, Field, ValidationError

LOGGER = logging.getLogger(__name__)
CLOUDFLARE_MODEL = "@cf/meta/llama-3.2-11b-vision-instruct"
Result = TypeVar("Result", bound=BaseModel)


class ColorChoice(BaseModel):
    color_type: str


class AppearanceChoice(ColorChoice):
    kibbe_type: str | None


class KibbeChoice(BaseModel):
    full_length: bool
    kibbe_type: str | None


class OutfitRanking(BaseModel):
    indices: list[int] = Field(min_length=5, max_length=5)


class OutfitReview(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    score: float = Field(ge=0, le=5)
    strength: str = Field(min_length=1, max_length=260)
    improvement: str = Field(min_length=1, max_length=260)


def configured() -> bool:
    return provider() is not None


def provider() -> str | None:
    if os.getenv("OBRAZ_MODEL_URL"):
        return "ollama" if _hosted_ollama_url() and os.getenv("OBRAZ_MODEL_TOKEN") else None
    if os.getenv("CLOUDFLARE_API_TOKEN") and re.fullmatch(
        r"[0-9a-fA-F]{32}", os.getenv("CLOUDFLARE_ACCOUNT_ID", "")
    ):
        return "cloudflare"
    if os.getenv("OLLAMA_MODEL"):
        return "ollama"
    if os.getenv("YANDEX_API_KEY") and os.getenv("YANDEX_FOLDER_ID"):
        return "yandex"
    if os.getenv("GEMINI_API_KEY"):
        return "gemini"
    return None


def generate_json(prompt, data, result_type: type[Result], *, photo=None) -> Result | None:
    selected = provider()
    if selected is None:
        return None
    text = prompt + "\n" + json.dumps(data, ensure_ascii=False, default=str)
    schema = result_type.model_json_schema()
    try:
        if selected == "ollama":
            raw = _ollama_text(text, schema, photo)
        elif selected == "cloudflare":
            raw = _cloudflare_text(text, schema, photo)
        elif selected == "yandex":
            raw = _yandex_text(text, schema, photo)
        else:
            raw = _gemini_text(text, schema, photo)
        raw = raw.strip()
        if raw.startswith("```") and raw.endswith("```"):
            raw = raw.split("\n", 1)[-1][:-3].strip()
        return result_type.model_validate_json(raw)
    except HTTPError as error:
        LOGGER.warning("%s request failed (HTTP %s)", selected, error.code)
    except (URLError, OSError, ValueError, ValidationError, KeyError, IndexError, TypeError, AttributeError) as error:
        LOGGER.warning("%s request failed (%s)", selected, type(error).__name__)
    return None


def _ollama_text(text, schema, photo):
    hosted = _hosted_ollama_url()
    if hosted:
        endpoint = f"{hosted}/api/chat"
        model = os.getenv("OLLAMA_MODEL", "qwen3-vl:2b-instruct")
        timeout = 140
    else:
        port = int(os.getenv("OBRAZ_OLLAMA_PORT", "11434"))
        endpoint = f"http://127.0.0.1:{port}/api/chat"
        model = os.environ["OLLAMA_MODEL"]
        timeout = 70
    message = {"role": "user", "content": text + "\nВерни JSON по схеме: " + json.dumps(schema)}
    if photo is not None:
        content, _ = photo
        message["images"] = [base64.b64encode(content).decode("ascii")]
    request = Request(
        endpoint,
        data=json.dumps({
            "model": model,
            "messages": [message],
            "stream": False,
            "format": schema,
            "options": {"temperature": 0.1, "num_predict": 420},
        }).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    if hosted:
        request.add_unredirected_header("Authorization", "Bearer " + os.environ["OBRAZ_MODEL_TOKEN"])
    with urlopen(request, timeout=timeout) as response:
        result = json.load(response)
    return result["message"]["content"]


def _hosted_ollama_url():
    url = os.getenv("OBRAZ_MODEL_URL", "").rstrip("/")
    try:
        parts = urlsplit(url)
        if (parts.scheme == "https" and parts.hostname and parts.username is None and parts.password is None
                and not (parts.path or parts.query or parts.fragment)):
            return url
    except ValueError:
        return None
    return None


def _cloudflare_text(text, schema, photo):
    account_id = os.environ["CLOUDFLARE_ACCOUNT_ID"]
    fields = ", ".join(schema["properties"])
    payload = {
        "messages": [{
            "role": "user",
            "content": text + f"\nAnswer with the values in one JSON object. Use exactly these keys: {fields}.",
        }],
        "max_tokens": 420,
        "temperature": 0.1,
    }
    if photo is not None:
        content, mime = photo
        encoded = base64.b64encode(content).decode("ascii")
        payload["image"] = f"data:{mime};base64,{encoded}"
    request = Request(
        f"https://api.cloudflare.com/client/v4/accounts/{account_id}/ai/run/{CLOUDFLARE_MODEL}",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    request.add_unredirected_header("Authorization", "Bearer " + os.environ["CLOUDFLARE_API_TOKEN"])
    with urlopen(request, timeout=30) as response:
        result = json.load(response)
    if not result["success"]:
        raise ValueError("Cloudflare inference failed")
    content = result["result"]["response"]
    if isinstance(content, dict):
        return json.dumps(content, ensure_ascii=False)
    if isinstance(content, str) and "{" in content:
        start = content.index("{")
        _, end = json.JSONDecoder().raw_decode(content, start)
        return content[start:end]
    return content


def _yandex_text(text, schema, photo):
    key = os.environ["YANDEX_API_KEY"]
    folder = os.environ["YANDEX_FOLDER_ID"]
    model = os.getenv("YANDEX_MODEL", "qwen3.6-35b-a3b")
    parts = [{"type": "text", "text": text}]
    if photo is not None:
        content, mime = photo
        encoded = base64.b64encode(content).decode("ascii")
        parts.append({"type": "image_url", "image_url": {"url": f"data:{mime};base64,{encoded}"}})
    request = Request(
        "https://ai.api.cloud.yandex.net/v1/chat/completions",
        data=json.dumps({
            "model": f"gpt://{folder}/{model}",
            **({"reasoning_effort": "none"} if model.startswith("qwen") else {}),
            "messages": [
                {"role": "system", "content": "Верни только JSON по схеме: " + json.dumps(schema)},
                {"role": "user", "content": parts},
            ],
        }).encode("utf-8"),
        headers={"Authorization": f"Api-Key {key}", "OpenAI-Project": folder, "Content-Type": "application/json"},
    )
    with urlopen(request, timeout=24) as response:
        result = json.load(response)
    return result["choices"][0]["message"]["content"]


def _gemini_text(text, schema, photo):
    key = os.environ["GEMINI_API_KEY"]
    model = quote(os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite"), safe="")
    parts = [{"text": text}]
    if photo is not None:
        content, mime = photo
        parts.append({"inlineData": {"mimeType": mime, "data": base64.b64encode(content).decode("ascii")}})
    request = Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
        data=json.dumps({
            "contents": [{"parts": parts}],
            "generationConfig": {
                "responseMimeType": "application/json",
                "responseJsonSchema": schema,
            },
        }).encode("utf-8"),
        headers={"x-goog-api-key": key, "Content-Type": "application/json"},
    )
    with urlopen(request, timeout=16) as response:
        result = json.load(response)
    parts = result["candidates"][0]["content"]["parts"]
    return "".join(part["text"] for part in parts if "text" in part and not part.get("thought"))
