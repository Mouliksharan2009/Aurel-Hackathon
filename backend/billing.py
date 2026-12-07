from __future__ import annotations

import json
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import httpx
from google.auth.transport.requests import Request
from google.oauth2 import service_account

from config import settings

SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]
API_ROOT = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"


class BillingError(Exception):
    def __init__(self, message: str, status_code: int = 400):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def _credentials():
    try:
        if settings.google_play_service_account_json:
            info = json.loads(settings.google_play_service_account_json)
            return service_account.Credentials.from_service_account_info(info, scopes=SCOPES)
        if settings.google_play_service_account_file:
            path = Path(settings.google_play_service_account_file)
            return service_account.Credentials.from_service_account_file(str(path), scopes=SCOPES)
    except Exception as exc:
        raise BillingError(f"Could not load Google Play credentials: {str(exc)[:180]}", 503) from exc
    raise BillingError("Google Play billing is not configured.", 503)


async def verify_google_play(product_id: str, purchase_token: str) -> dict[str, Any]:
    if not settings.billing_ready:
        raise BillingError(
            "Google Play billing is not configured. Add GOOGLE_PLAY_SERVICE_ACCOUNT_FILE "
            "or GOOGLE_PLAY_SERVICE_ACCOUNT_JSON to the backend secrets.",
            503,
        )
    if product_id not in settings.google_play_products:
        raise BillingError(f"Unknown subscription product: {product_id}", 400)
    if not purchase_token.strip():
        raise BillingError("A purchase token is required.", 400)

    credentials = _credentials()
    try:
        credentials.refresh(Request())
    except Exception as exc:
        raise BillingError(f"Google Play authentication failed: {str(exc)[:180]}", 502) from exc

    token = urllib.parse.quote(purchase_token, safe="")
    product = urllib.parse.quote(product_id, safe="")
    url = f"{API_ROOT}/{settings.google_play_package_name}/purchases/subscriptions/{product}/tokens/{token}"
    headers = {"Authorization": f"Bearer {credentials.token}"}
    try:
        async with httpx.AsyncClient(timeout=30) as client:
            response = await client.get(url, headers=headers)
            if response.status_code >= 400:
                raise BillingError(
                    f"Google Play verification failed ({response.status_code}): {response.text[:180]}",
                    502,
                )
            data = response.json()
            if not isinstance(data, dict):
                raise BillingError("Google Play returned an invalid purchase response.", 502)
            expiry_ms = int(data.get("expiryTimeMillis") or 0)
            if expiry_ms <= 0:
                raise BillingError("Google Play returned no subscription expiry.", 502)
            expires_at = datetime.fromtimestamp(expiry_ms / 1000, tz=timezone.utc)
            if expires_at <= datetime.now(timezone.utc):
                raise BillingError("This subscription has expired.", 402)
            if int(data.get("acknowledgementState") or 0) == 0:
                ack_url = f"{url}:acknowledge"
                ack = await client.post(ack_url, headers=headers, json={})
                if ack.status_code >= 400:
                    raise BillingError(
                        f"Google Play acknowledgement failed ({ack.status_code}): {ack.text[:180]}",
                        502,
                    )
    except BillingError:
        raise
    except Exception as exc:
        raise BillingError(f"Google Play verification error: {str(exc)[:180]}", 502) from exc

    return {
        "product_id": product_id,
        "purchase_token": purchase_token,
        "expires_at": expires_at,
        "raw": data,
    }
