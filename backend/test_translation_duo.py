"""Two-participant integration check for the interpreter agent.

This bypasses Supabase auth only for the synthetic test participants; it uses
the same DB session shape, LiveKit room, agent metadata and tokens as the
production endpoint. The production endpoint itself still requires Supabase
auth for both phones.
"""

from __future__ import annotations

import asyncio
import io
import json
import sys
import time
import uuid
from pathlib import Path
from typing import Any

import av
import httpx
from livekit import rtc

BACKEND = Path(__file__).resolve().parent
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))

import db  # noqa: E402
import main  # noqa: E402
import providers  # noqa: E402


def mp3_to_pcm(mp3: bytes) -> bytes:
    container = av.open(io.BytesIO(mp3))
    resampler = av.AudioResampler(format="s16", layout="mono", rate=16000)
    chunks: list[bytes] = []
    for frame in container.decode(audio=0):
        for resampled in resampler.resample(frame):
            chunks.append(resampled.to_ndarray().tobytes())
    for resampled in resampler.resample(None):
        chunks.append(resampled.to_ndarray().tobytes())
    container.close()
    return b"".join(chunks)


async def publish(source: rtc.AudioSource, pcm: bytes) -> None:
    for offset in range(0, len(pcm), 640):
        chunk = pcm[offset : offset + 640]
        if not chunk:
            continue
        await source.capture_frame(
            rtc.AudioFrame(
                data=chunk,
                sample_rate=16000,
                num_channels=1,
                samples_per_channel=len(chunk) // 2,
            )
        )
        await asyncio.sleep(0.02)


class Phone:
    def __init__(self, name: str) -> None:
        self.name = name
        self.room = rtc.Room()
        self.source = rtc.AudioSource(16000, 1)
        self.packets: list[dict[str, Any]] = []
        self.room.on("data_received")(self._on_data)

    def _on_data(self, packet: rtc.DataPacket) -> None:
        if packet.topic != "aurel.translate":
            return
        try:
            payload = json.loads(packet.data.decode("utf-8"))
        except Exception:
            return
        self.packets.append(payload)
        if payload.get("type") in {"ready", "segment", "error"}:
            print(
                self.name,
                payload.get("type"),
                "role=",
                payload.get("role"),
                "dir=",
                payload.get("direction"),
                "target=",
                payload.get("target_language"),
                "orig=",
                (payload.get("original") or "")[:70],
                "trans=",
                (payload.get("translation") or "")[:70],
                flush=True,
            )

    async def connect(self, url: str, token: str) -> None:
        await self.room.connect(url, token, options=rtc.RoomOptions(auto_subscribe=False))
        track = rtc.LocalAudioTrack.create_audio_track("microphone", self.source)
        await self.room.local_participant.publish_track(
            track,
            rtc.TrackPublishOptions(source=rtc.TrackSource.SOURCE_MICROPHONE),
        )

    async def close(self) -> None:
        await self.room.disconnect()


async def main_async() -> None:
    user_a = f"dev_duo_a_{uuid.uuid4().hex[:8]}"
    user_b = f"dev_duo_b_{uuid.uuid4().hex[:8]}"
    for user in (user_a, user_b):
        db.ensure_user(user, "Duo test", None, "device")
    session_id = f"ts_{uuid.uuid4().hex[:16]}"
    room_name = f"aurel_tr_{uuid.uuid4().hex[:16]}"
    code = "".join(
        __import__("secrets").choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        for _ in range(8)
    )
    row = db.create_translation_session(
        session_id=session_id,
        code=code,
        mode="duo",
        room_name=room_name,
        creator_user_id=user_a,
        creator_language="te-IN",
        peer_language="en-IN",
        expires_at=main.datetime.now(main.timezone.utc) + main.timedelta(minutes=30),
    )
    row = db.join_translation_session(code=code, user_id=user_b, language="en-IN")
    assert row is not None
    token_a = main._translation_token(
        row,
        user_id=user_a,
        my_language="te-IN",
        peer_language="en-IN",
        role="creator",
        max_segments=10,
        display_name="Person A",
    )
    token_b = main._translation_token(
        row,
        user_id=user_b,
        my_language="en-IN",
        peer_language="te-IN",
        role="joiner",
        max_segments=10,
        display_name="Person B",
    )
    await main._create_translation_room(row)
    a = Phone("A")
    b = Phone("B")
    try:
        await asyncio.gather(
            a.connect(token_a["url"], token_a["token"]),
            b.connect(token_b["url"], token_b["token"]),
        )
        await asyncio.sleep(3.0)
        telugu = (
            "\u0c2e\u0c3e\u0c30\u0c4d\u0c15\u0c46\u0c1f\u0c4d "
            "\u0c26\u0c17\u0c4d\u0c17\u0c30 "
            "\u0c30\u0c48\u0c32\u0c4d\u0c35\u0c47 "
            "\u0c38\u0c4d\u0c1f\u0c47\u0c37\u0c28\u0c4d "
            "\u0c0e\u0c15\u0c4d\u0c15\u0c21?"
        )
        english = "It is behind the vegetable market."
        for phone, text, language, wait in (
            (a, telugu, "te-IN", 7.0),
            (b, english, "en-IN", 7.0),
        ):
            mp3, _mime = await providers.synthesize(text, language)
            pcm = mp3_to_pcm(mp3)
            print("sending", phone.name, language, f"{len(pcm) / 32000:.2f}s", flush=True)
            await publish(phone.source, pcm)
            await asyncio.sleep(wait)
        segments_a = [p for p in a.packets if p.get("type") == "segment"]
        segments_b = [p for p in b.packets if p.get("type") == "segment"]
        print("A segments", [(p.get("role"), p.get("direction"), p.get("target_language")) for p in segments_a], flush=True)
        print("B segments", [(p.get("role"), p.get("direction"), p.get("target_language")) for p in segments_b], flush=True)
        assert any(
            p.get("role") == "self" and p.get("direction") == "outbound" for p in segments_a
        ), "Person A did not receive their outbound turn"
        assert any(
            p.get("role") == "peer" and p.get("target_language") == "en-IN"
            for p in segments_b
        ), "Person B did not get the English translation"
        assert any(
            p.get("role") == "self" and p.get("direction") == "outbound" for p in segments_b
        ), "Person B did not receive their outbound turn"
        assert any(
            p.get("role") == "peer" and p.get("target_language") == "te-IN"
            for p in segments_a
        ), "Person A did not get the Telugu translation"
        print("duo routing assertions passed", flush=True)
    finally:
        await asyncio.gather(a.close(), b.close(), return_exceptions=True)
        ended = db.end_translation_session(session_id, user_a)
        if ended is not None:
            await main._delete_translation_room(ended["room_name"])
        db.close_pool()


if __name__ == "__main__":
    started = time.monotonic()
    asyncio.run(main_async())
    print("elapsed", round(time.monotonic() - started, 1), flush=True)
