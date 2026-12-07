from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal

import httpx
from fastapi import Header, HTTPException

import db
from config import settings


class AuthError(Exception):
    def __init__(self, message: str, status_code: int = 401):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


@dataclass
class AuthContext:
    user_id: str
    mode: Literal["supabase", "device"]
    email: str | None = None
    access_token: str | None = None


def _headers(access_token: str | None = None) -> dict[str, str]:
    headers = {
        "apikey": settings.supabase_anon_key,
        "Content-Type": "application/json",
        "Accept": "application/json",
    }
    if access_token:
        headers["Authorization"] = f"Bearer {access_token}"
    elif settings.supabase_anon_key:
        headers["Authorization"] = f"Bearer {settings.supabase_anon_key}"
    return headers


def _error_message(data: Any, status_code: int) -> str:
    if isinstance(data, dict):
        for key in ("msg", "message", "error_description", "error"):
            value = data.get(key)
            if isinstance(value, str) and value.strip():
                return value.strip()
    if status_code == 400:
        return "Supabase rejected the request. Check the email/password and Auth settings."
    return f"Supabase Auth returned {status_code}."


async def _post(path: str, payload: dict[str, Any], access_token: str | None = None) -> dict[str, Any]:
    if not settings.auth_ready:
        raise AuthError("Supabase Auth is not configured.", 503)
    async with httpx.AsyncClient(timeout=30) as client:
        response = await client.post(
            f"{settings.supabase_url}/auth/v1{path}",
            headers=_headers(access_token),
            json=payload,
        )
    try:
        data = response.json()
    except Exception:
        data = {}
    if response.status_code >= 400:
        status = 429 if response.status_code == 429 else 401
        raise AuthError(_error_message(data, response.status_code), status)
    return data if isinstance(data, dict) else {}


async def _get(path: str, access_token: str) -> dict[str, Any]:
    if not settings.auth_ready:
        raise AuthError("Supabase Auth is not configured.", 503)
    async with httpx.AsyncClient(timeout=30) as client:
        response = await client.get(
            f"{settings.supabase_url}/auth/v1{path}",
            headers=_headers(access_token),
        )
    try:
        data = response.json()
    except Exception:
        data = {}
    if response.status_code >= 400:
        status = 429 if response.status_code == 429 else 401
        raise AuthError(_error_message(data, response.status_code), status)
    return data if isinstance(data, dict) else {}


def _user_payload(response: dict[str, Any]) -> dict[str, Any] | None:
    user = response.get("user")
    if isinstance(user, dict):
        return user
    if response.get("id") and response.get("email"):
        return response
    return None


def _session_payload(response: dict[str, Any], fallback_user: dict[str, Any] | None = None) -> dict[str, Any]:
    user = _user_payload(response) or fallback_user or {}
    session = {
        "access_token": response.get("access_token"),
        "refresh_token": response.get("refresh_token"),
        "token_type": response.get("token_type", "bearer"),
        "expires_in": response.get("expires_in", 3600),
        "user": {
            "id": user.get("id"),
            "email": user.get("email"),
            "display_name": (user.get("user_metadata") or {}).get("display_name")
            if isinstance(user.get("user_metadata"), dict)
            else None,
        },
    }
    return session


async def signup(email: str, password: str, display_name: str | None = None) -> dict[str, Any]:
    payload: dict[str, Any] = {"email": email, "password": password}
    if display_name:
        payload["data"] = {"display_name": display_name}
    response = await _post("/signup", payload)
    session = _session_payload(response)
    if session.get("access_token"):
        user = session["user"]
        db.ensure_user(
            user["id"],
            user.get("display_name") or display_name or "AUREL listener",
            user.get("email"),
            "supabase",
        )
    return {
        **session,
        "confirmation_required": not bool(session.get("access_token")),
    }


async def login(email: str, password: str) -> dict[str, Any]:
    response = await _post("/token?grant_type=password", {"email": email, "password": password})
    session = _session_payload(response)
    if not session.get("access_token") or not session.get("user", {}).get("id"):
        raise AuthError("Supabase did not return a session.", 502)
    user = session["user"]
    db.ensure_user(
        user["id"],
        user.get("display_name") or "AUREL listener",
        user.get("email"),
        "supabase",
    )
    return {**session, "confirmation_required": False}


async def refresh(refresh_token: str) -> dict[str, Any]:
    response = await _post(
        "/token?grant_type=refresh_token", {"refresh_token": refresh_token}
    )
    session = _session_payload(response)
    if not session.get("access_token"):
        raise AuthError("Could not refresh the Supabase session.", 401)
    return session


async def get_user(access_token: str) -> dict[str, Any]:
    user = await _get("/user", access_token)
    if not user.get("id"):
        raise AuthError("Supabase session is not valid.", 401)
    return user


async def logout(access_token: str) -> None:
    if not settings.auth_ready:
        return
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            await client.post(
                f"{settings.supabase_url}/auth/v1/logout",
                headers=_headers(access_token),
            )
    except Exception:
        pass


async def resolve_auth(
    authorization: str | None = Header(default=None, alias="Authorization"),
    x_aurel_device: str | None = Header(default=None, alias="X-Aurel-Device"),
) -> AuthContext:
    if authorization and authorization.strip():
        if not settings.auth_ready:
            raise HTTPException(status_code=503, detail="Supabase Auth is not configured.")
        parts = authorization.strip().split(" ", 1)
        token = parts[1].strip() if len(parts) == 2 and parts[0].lower() == "bearer" else ""
        if not token:
            raise HTTPException(status_code=401, detail="Invalid Authorization header.")
        try:
            user = await get_user(token)
        except AuthError as exc:
            raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc
        email = user.get("email")
        metadata = user.get("user_metadata") if isinstance(user.get("user_metadata"), dict) else {}
        display_name = metadata.get("display_name") or (email.split("@")[0] if email else None)
        db.ensure_user(
            str(user["id"]),
            display_name or "AUREL listener",
            email,
            "supabase",
        )
        return AuthContext(
            user_id=str(user["id"]),
            mode="supabase",
            email=email,
            access_token=token,
        )

    if x_aurel_device and len(x_aurel_device.strip()) >= 8:
        device_id = x_aurel_device.strip()
        db.ensure_user(device_id, "AUREL guest", None, "device")
        return AuthContext(user_id=device_id, mode="device")

    raise HTTPException(
        status_code=401,
        detail="Sign in or provide the X-Aurel-Device header for guest access.",
    )
