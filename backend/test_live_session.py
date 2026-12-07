"""End-to-end smoke test for the AUREL live voice stack.

This does not use a phone. It asks the local backend for a LiveKit token,
joins the room, waits for the agent to greet, counts real audio frames and
prints live transcripts, then closes the session.

Run from the repository root while the backend and agent are running:

    backend\\.venv\\Scripts\\python.exe backend\\test_live_session.py

Optional:

    --api http://127.0.0.1:8000
    --device dev_e2e_check_001
    --seconds 25
    --language hi-IN
    --switch-to ta-IN
"""

from __future__ import annotations

import argparse
import asyncio
import json
import sys

import httpx
from livekit import rtc

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


async def run(
    api_base: str,
    device_id: str,
    wait_seconds: int,
    language: str,
    switch_to: str,
) -> int:
    async with httpx.AsyncClient(timeout=30) as client:
        health = await client.get(f"{api_base}/health")
        health.raise_for_status()
        summary = health.json()
        print(
            "health:",
            {
                "ok": summary.get("ok"),
                "database": summary.get("database"),
                "livekit": summary.get("livekit"),
                "sarvam": summary.get("sarvam"),
                "models": summary.get("models"),
            },
        )
        if not summary.get("ok"):
            print("Backend is not ready. Fix /health before testing voice.")
            return 1

        response = await client.post(
            f"{api_base}/v1/voice/token",
            headers={"X-Aurel-Device": device_id},
            json={"language": language, "display_name": "AUREL test"},
        )
        response.raise_for_status()
        credentials = response.json()

    print("requested language:", language)
    print("token language:", credentials.get("language"))
    if credentials.get("language") != language:
        print(
            "FAIL: the token endpoint changed the selected language from "
            f"{language!r} to {credentials.get('language')!r}."
        )
        await _end_session(api_base, device_id, credentials["session_id"])
        return 1

    room = rtc.Room()
    audio_frames = 0
    transcripts: list[str] = []
    agent_joined = asyncio.Event()
    agent_listening = asyncio.Event()
    language_changed = asyncio.Event()
    agent_language: list[str] = []

    @room.on("participant_connected")
    def on_participant(participant: rtc.RemoteParticipant) -> None:
        print("participant:", participant.identity)
        print("participant attributes:", dict(participant.attributes))
        reported = participant.attributes.get("aurel.language")
        if reported:
            agent_language.append(reported)
        agent_joined.set()

    @room.on("participant_attributes_changed")
    def on_attributes_changed(
        changed: dict[str, str],
        participant: rtc.Participant,
    ) -> None:
        print("attributes changed:", dict(changed))
        reported = changed.get("aurel.language")
        if reported:
            agent_language.append(reported)
            if reported != language:
                language_changed.set()
        if changed.get("lk.agent.state") == "listening":
            agent_listening.set()
        if changed:
            agent_joined.set()

    @room.on("track_subscribed")
    def on_track(track: rtc.Track, publication, participant) -> None:
        if track.kind != rtc.TrackKind.KIND_AUDIO:
            return
        print("audio track:", participant.identity)
        agent_joined.set()

        async def read_audio() -> None:
            nonlocal audio_frames
            stream = rtc.AudioStream(track)
            async for _event in stream:
                audio_frames += 1

        asyncio.create_task(read_audio())

    @room.on("transcription_received")
    def on_transcript(segments, participant) -> None:
        agent_joined.set()
        for segment in segments:
            transcripts.append(segment.text)
            print("transcript:", segment.text)

    print("joining:", credentials["room"])
    await room.connect(credentials["url"], credentials["token"])
    print("joined as:", room.local_participant.identity)
    print("room metadata:", room.metadata)
    # The agent can be dispatched and join before this client connects, so the
    # participant_connected event may already have fired.
    for participant in room.remote_participants.values():
        print("existing participant:", participant.identity)
        print("existing attributes:", dict(participant.attributes))
        reported = participant.attributes.get("aurel.language")
        if reported:
            agent_language.append(reported)
        if participant.attributes.get("lk.agent.state") == "listening":
            agent_listening.set()
    if room.remote_participants:
        agent_joined.set()

    try:
        await asyncio.wait_for(agent_joined.wait(), timeout=70)
    except asyncio.TimeoutError:
        print("agent did not join within 70 seconds")
        await room.disconnect()
        await _end_session(api_base, device_id, credentials["session_id"])
        return 1

    if switch_to:
        try:
            await asyncio.wait_for(agent_listening.wait(), timeout=20)
        except asyncio.TimeoutError:
            pass
        print("requesting language switch:", switch_to)
        await room.local_participant.publish_data(
            json.dumps({"type": "set_language", "language": switch_to}),
            reliable=True,
            topic="aurel.control",
        )
        try:
            await asyncio.wait_for(language_changed.wait(), timeout=30)
        except asyncio.TimeoutError:
            print("FAIL: the agent did not publish the switched language.")
            await room.disconnect()
            await _end_session(api_base, device_id, credentials["session_id"])
            return 1
        print("agent switched language:", agent_language[-1])

    await asyncio.sleep(wait_seconds)
    await room.disconnect()
    await _end_session(api_base, device_id, credentials["session_id"])

    print("audio frames:", audio_frames)
    print("transcript segments:", len(transcripts))
    if transcripts:
        print("first transcript:", transcripts[0])
    if audio_frames == 0:
        print("FAIL: the agent joined but no audio was received.")
        return 1
    expected_language = switch_to or language
    if not agent_language:
        print("FAIL: the agent did not publish its effective language.")
        return 1
    if agent_language[-1] != expected_language:
        print(
            "FAIL: the agent joined with language "
            f"{agent_language[-1]!r}, expected {expected_language!r}."
        )
        return 1
    if not transcripts:
        print("FAIL: no live transcript was received.")
        return 1
    print("PASS: LiveKit agent audio, transcripts and language metadata are flowing.")
    return 0


async def _end_session(api_base: str, device_id: str, session_id: str) -> None:
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.post(
                f"{api_base}/v1/voice/end",
                headers={"X-Aurel-Device": device_id},
                json={"session_id": session_id},
            )
            print("session end:", response.status_code)
    except Exception as exc:  # best effort
        print("session end failed:", exc)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--api", default="http://127.0.0.1:8000")
    parser.add_argument("--device", default="dev_e2e_check_001")
    parser.add_argument("--seconds", type=int, default=25)
    parser.add_argument("--language", default="en-IN")
    parser.add_argument(
        "--switch-to",
        default="",
        help="Send a mid-session language switch and wait for the agent to confirm.",
    )
    args = parser.parse_args()
    return asyncio.run(
        run(
            args.api.rstrip("/"),
            args.device,
            args.seconds,
            args.language,
            args.switch_to,
        )
    )


if __name__ == "__main__":
    sys.exit(main())
