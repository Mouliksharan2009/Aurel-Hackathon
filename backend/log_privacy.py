"""Keep provider debug payloads from persisting conversation content."""

from __future__ import annotations

import logging

_REDACTED = "[conversation content redacted]"
_SENSITIVE_ATTRS = (
    "raw_data",
    "lk.pii.text",
    "lk.pii.user_transcript",
    "user_transcript",
    "transcript",
)


class ConversationPrivacyFilter(logging.Filter):
    def filter(self, record: logging.LogRecord) -> bool:
        if hasattr(record, "raw_data"):
            try:
                record.raw_data = _REDACTED  # type: ignore[attr-defined]
            except Exception:
                pass
        for attribute in _SENSITIVE_ATTRS:
            if attribute == "raw_data" or not hasattr(record, attribute):
                continue
            try:
                setattr(record, attribute, _REDACTED)
            except Exception:
                pass
        return True


_FILTER = ConversationPrivacyFilter()


def install_privacy_log_filter() -> None:
    """Attach the filter to every current root handler.

    LiveKit's CLI configures logging after application imports, so call this at
    import time and again from the job entrypoint. Provider transcript payloads
    are DEBUG extras; the filter is a second line of defence behind INFO levels.
    """
    root = logging.getLogger()
    for handler in root.handlers:
        if not any(isinstance(item, ConversationPrivacyFilter) for item in handler.filters):
            handler.addFilter(_FILTER)
    for name in (
        "livekit",
        "livekit.plugins.sarvam",
        "livekit.plugins.sarvam.log",
        "livekit.plugins.sarvam.log.SpeechStream",
    ):
        logging.getLogger(name).setLevel(logging.INFO)
