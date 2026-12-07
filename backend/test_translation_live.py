"""Integration check for the live interpreter.

Requires a running backend, the ``aurel-translate`` worker, network access to
LiveKit/Sarvam, and the normal secrets file. It joins as a synthetic phone,
publishes real synthesized speech, and prints the routed data packets.

This is intentionally an integration probe, not a unit test: it verifies the
actual STT -> context translation -> LiveKit data path end to end.
"""

from __future__ import annotations

import asyncio
import base64
import io
import json
import time
from typing import Any

import av
import httpx
from livekit import rtc

BASE_URL = "http://127.0.0.1:8000"
DEVICE = "dev_translator_integration"


async def create_session() -> dict[str, Any]:
    response = httpx.post(
        f"{BASE_URL}/v1/translate/session",
        headers={"X-Aurel-Device": DEVICE},
        json={
            "mode": "solo",
            "my_language": "te-IN",
            "peer_language": "en-IN",
            "display_name": "Interpreter test",
        },
        timeout=120,
    )
    response.raise_for_status()
    return response.json()


async def synthesize(text: str, language: str) -> bytes:
    response = httpx.post(
        f"{BASE_URL}/v1/tts",
        headers={"X-Aurel-Device": DEVICE},
        json={"text": text, "language": language},
        timeout=90,
    )
    response.raise_for_status()
    return base64.b64decode(response.json()["audio_base64"])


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


async def publish_pcm(source: rtc.AudioSource, pcm: bytes) -> None:
    chunk_bytes = 640  # 20 ms of 16 kHz mono int16
    for offset in range(0, len(pcm), chunk_bytes):
        chunk = pcm[offset : offset + chunk_bytes]
        if not chunk:
            continue
        samples = len(chunk) // 2
        await source.capture_frame(
            rtc.AudioFrame(
                data=chunk,
                sample_rate=16000,
                num_channels=1,
                samples_per_channel=samples,
            )
        )
        await asyncio.sleep(0.02)


async def main() -> None:
    session = await create_session()
    print("session", session["session_id"], "code", session["code"], flush=True)
    received: list[dict[str, Any]] = []
    room = rtc.Room()

    @room.on("data_received")
    def on_data(packet: rtc.DataPacket) -> None:
        if packet.topic != "aurel.translate":
            return
        try:
            payload = json.loads(packet.data.decode("utf-8"))
        except Exception:
            return
        received.append(payload)
        print(
            "packet",
            payload.get("type"),
            payload.get("role", ""),
            payload.get("direction", ""),
            payload.get("source_language", ""),
            "->",
            payload.get("target_language", ""),
            "original=",
            (payload.get("original") or "")[:90],
            "translation=",
            (payload.get("translation") or "")[:90],
            flush=True,
        )

    await room.connect(
        session["url"],
        session["token"],
        options=rtc.RoomOptions(auto_subscribe=False),
    )
    source = rtc.AudioSource(16000, 1)
    track = rtc.LocalAudioTrack.create_audio_track("microphone", source)
    await room.local_participant.publish_track(
        track,
        rtc.TrackPublishOptions(source=rtc.TrackSource.SOURCE_MICROPHONE),
    )
    await asyncio.sleep(2.0)

    # Telugu first: this should route outbound from the owner to English.
    telugu = (
        "\u0c2e\u0c3e\u0c30\u0c4d\u0c15\u0c46\u0c1f\u0c4d "
        "\u0c26\u0c17\u0c4d\u0c17\u0c30 \u0c09\u0c28\u0c4d\u0c28 "
        "\u0c30\u0c48\u0c32\u0c4d\u0c35\u0c47 "
        "\u0c38\u0c4d\u0c1f\u0c47\u0c37\u0c28\u0c4d "
        "\u0c0e\u0c15\u0c4d\u0c15\u0c21?"
    )
    english = "It is just behind the vegetable market."
    for text, language, wait in (
        (telugu, "te-IN", 6.0),
        (english, "en-IN", 6.0),
    ):
        pcm = mp3_to_pcm(await synthesize(text, language))
        print("sending", language, f"{len(pcm) / 32000:.2f}s", flush=True)
        await publish_pcm(source, pcm)
        await asyncio.sleep(wait)

    await asyncio.sleep(2)
    print("received", len(received), "packets", flush=True)
    await room.disconnect()
    end = httpx.post(
        f"{BASE_URL}/v1/translate/session/{session['session_id']}/end",
        headers={"X-Aurel-Device": DEVICE},
        timeout=60,
    )
    print("ended", end.status_code, flush=True)


if __name__ == "__main__":
    started = time.monotonic()
    asyncio.run(main())
    print("elapsed", round(time.monotonic() - started, 1), flush=True)
