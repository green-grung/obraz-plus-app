"""Gemini calls for appearance analysis, outfit ranking and outfit reviews."""

import base64
import json
import logging
import os
from typing import TypeVar
from urllib.error import URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

from pydantic import BaseModel, ConfigDict, Field, ValidationError

LOGGER = logging.getLogger(__name__)
Result = TypeVar("Result", bound=BaseModel)


class AppearanceChoice(BaseModel):
    color_type: str
    kibbe_type: str | None


class OutfitRanking(BaseModel):
    indices: list[int] = Field(min_length=5, max_length=5)


class OutfitReview(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    score: float = Field(ge=0, le=5)
    strength: str = Field(min_length=1, max_length=260)
    improvement: str = Field(min_length=1, max_length=260)


def configured() -> bool:
    return bool(os.getenv("GEMINI_API_KEY"))


def generate_json(prompt, data, result_type: type[Result], *, photo=None) -> Result | None:
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        return None
    model = quote(os.getenv("GEMINI_MODEL", "gemini-4-hydrogen"), safe="")
    parts = [{"text": prompt + "\n" + json.dumps(data, ensure_ascii=False, default=str)}]
    if photo is not None:
        content, mime = photo
        parts.append({"inlineData": {"mimeType": mime, "data": base64.b64encode(content).decode("ascii")}})
    request = Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
        data=json.dumps({
            "contents": [{"parts": parts}],
            "generationConfig": {
                "responseMimeType": "application/json",
                "responseJsonSchema": result_type.model_json_schema(),
            },
        }).encode("utf-8"),
        headers={"x-goog-api-key": key, "Content-Type": "application/json"},
    )
    try:
        with urlopen(request, timeout=16) as response:
            result = json.load(response)
        candidates = result["candidates"]
        text = "".join(p["text"] for p in candidates[0]["content"]["parts"] if "text" in p and not p.get("thought"))
        return result_type.model_validate_json(text)
    except (URLError, OSError, ValueError, ValidationError, KeyError, IndexError, TypeError) as error:
        LOGGER.warning("Gemini request failed (%s)", type(error).__name__)
        return None
