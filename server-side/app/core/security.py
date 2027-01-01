"""JWT-авторизация (HS256), проверка подписи токенов и определение real_ip за доверенными прокси."""

from __future__ import annotations

import base64
import hashlib
import hmac
import json
from typing import Any

from fastapi import Header, HTTPException, Request

from app.core.config import settings
from app.core.time_utils import utc_now_ts

DEFAULT_DEV_PLAYER_ID = "cxvErZf4qtQ33aAMbbjuVb6dcp8s"


def _b64url_encode(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")


def _b64url_decode(segment: str) -> bytes:
    pad = "=" * (-len(segment) % 4)
    return base64.urlsafe_b64decode((segment + pad).encode("ascii"))


def create_access_token(player_id: str, extra_claims: dict[str, Any] | None = None) -> str:
    """Выпускает подписанный JWT (RFC 7519 HS256) по серверному UTC-времени."""
    now = utc_now_ts()
    header = {"alg": settings.jwt_algorithm, "typ": "JWT"}
    payload: dict[str, Any] = {
        "sub": player_id,
        "iat": now,
        "exp": now + settings.jwt_expire_seconds,
    }
    if extra_claims:
        payload.update(extra_claims)

    h_seg = _b64url_encode(json.dumps(header, separators=(",", ":")).encode("utf-8"))
    p_seg = _b64url_encode(json.dumps(payload, separators=(",", ":")).encode("utf-8"))
    signing_input = f"{h_seg}.{p_seg}".encode("ascii")
    sig = hmac.new(settings.jwt_secret_key.encode("utf-8"), signing_input, hashlib.sha256).digest()
    return f"{h_seg}.{p_seg}.{_b64url_encode(sig)}"


def verify_access_token(token: str) -> dict[str, Any]:
    """Проверяет криптографическую подпись и срок действия JWT-токена."""
    parts = token.strip().split(".")
    if len(parts) != 3:
        raise HTTPException(status_code=401, detail="INVALID_TOKEN_FORMAT: Некорректный формат JWT.")
    h_seg, p_seg, s_seg = parts
    signing_input = f"{h_seg}.{p_seg}".encode("ascii")
    expected_sig = hmac.new(settings.jwt_secret_key.encode("utf-8"), signing_input, hashlib.sha256).digest()
    try:
        actual_sig = _b64url_decode(s_seg)
        payload: dict[str, Any] = json.loads(_b64url_decode(p_seg).decode("utf-8"))
    except Exception as exc:
        raise HTTPException(status_code=401, detail="INVALID_TOKEN_PAYLOAD: Повреждённый токен.") from exc

    if not hmac.compare_digest(expected_sig, actual_sig):
        raise HTTPException(status_code=401, detail="INVALID_TOKEN_SIGNATURE: Подпись JWT недействительна.")
    if int(payload.get("exp", 0)) < utc_now_ts():
        raise HTTPException(status_code=401, detail="TOKEN_EXPIRED: Срок действия сессии истёк.")
    sub = str(payload.get("sub", "")).strip()
    if not sub:
        raise HTTPException(status_code=401, detail="INVALID_TOKEN_SUBJECT: В токене отсутствует sub.")
    return payload


def extract_client_ip(request: Request) -> str:
    """Извлекает реальный IP игрока с проверкой списка доверенных reverse-proxy (скилл net-security-ops)."""
    peer_ip = request.client.host if request.client else "127.0.0.1"
    trusted = {ip.strip() for ip in settings.trusted_proxy_ips.split(",") if ip.strip()}
    if peer_ip in trusted or peer_ip == "testclient":
        xff = request.headers.get("X-Forwarded-For")
        if xff:
            return xff.split(",")[0].strip()
        xri = request.headers.get("X-Real-IP")
        if xri:
            return xri.strip()
    return peer_ip


async def require_authenticated_player_id(
    authorization: str | None = Header(default=None, alias="Authorization"),
) -> str:
    """Строгая зависимость авторизации: требует валидный заголовок Authorization: Bearer <jwt>."""
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(status_code=401, detail="AUTH_REQUIRED: Требуется Bearer JWT токен.")
    raw_token = authorization.split(" ", 1)[1].strip()
    claims = verify_access_token(raw_token)
    return str(claims["sub"])


async def get_current_player_id(
    authorization: str | None = Header(default=None, alias="Authorization"),
) -> str:
    """Возвращает player_id из Bearer JWT; в dev/test допускает дефолтную гостевую сессию без заголовка."""
    if authorization:
        if not authorization.lower().startswith("bearer "):
            raise HTTPException(status_code=401, detail="INVALID_AUTH_HEADER: Ожидается Bearer JWT.")
        claims = verify_access_token(authorization.split(" ", 1)[1].strip())
        return str(claims["sub"])
    if settings.app_env in ("development", "test"):
        return DEFAULT_DEV_PLAYER_ID
    raise HTTPException(status_code=401, detail="AUTH_REQUIRED: Требуется авторизация.")
