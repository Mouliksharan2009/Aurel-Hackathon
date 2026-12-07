# AUREL live voice integration

AUREL now has a working live voice path alongside the original demo screen.
This note records the actual stack, why it is shaped this way, and what remains
before production.

## Working pipeline

```text
Flutter (livekit_client 2.14)
  -> FastAPI /v1/voice/token (short-lived room token + agent dispatch)
  -> LiveKit Cloud room
  -> Python LiveKit agent
       STT: sarvam.STT(model="saaras:v4", mode="transcribe")
       LLM: openai.LLM(model="deepseekv4.1-flash-1017", base_url="https://api.sarvam.ai/v2")
       TTS: sarvam.TTS(model="bulbul:v3", speaker="shubh")
```

One Sarvam key covers STT, DeepSeek through Token Factory and TTS. The legacy
`saaras:v4` streaming path is used instead of `STTRealtime` because realtime STT
may require a Sarvam subscription.

### Why `openai.LLM` for DeepSeek

Sarvam's official LiveKit LLM plugin exposes a fixed model list that does not
include `deepseekv4.1-flash-1017`. Sarvam also exposes an OpenAI-compatible
endpoint at `https://api.sarvam.ai/v2`, so the agent uses LiveKit's generic
`openai.LLM` with that base URL. This was verified directly against the model.

### Why `bulbul:v3`

`bulbul:v3` with the `shubh` speaker was the verified working TTS configuration.
The current backend default is `bulbul:v3`; change `SARVAM_TTS_MODEL` and
`SARVAM_TTS_SPEAKER` together if you move to another voice.

## Token service

`POST /v1/voice/token` validates the development `X-Aurel-Device` header, creates
a LiveKit room with explicit `aurel` agent dispatch, records a voice session in
Supabase Postgres and returns:

```json
{
  "url": "wss://…",
  "token": "…",
  "room": "aurel_…",
  "identity": "aurel_user_…",
  "session_id": "vs_…",
  "expires_in": 600,
  "model": "deepseekv4.1-flash-1017"
}
```

The client never receives a provider key. The agent name is configured with
`LIVEKIT_AGENT_NAME=aurel` (also the `backend/config.py` default).

## Flutter session

The real screen is `lib/features/voice/live_voice_session_screen.dart`. It uses
the high-level `livekit_client` `Session` with a `CustomTokenSource`, publishes
the microphone automatically, maps agent state to the AUREL orb, shows live
transcripts, supports mute, sends a manual interrupt over the
`aurel.control` data topic, and calls `/v1/voice/end` when leaving.

The original demo screen remains at `/session` and is offered as a fallback when
the backend is unreachable.

## Audio session and route handling

LiveKit owns the Android communication session on the live path. At startup the
app calls `LiveKitClient.initialize` with a communication audio-session preset;
LiveKit then requests audio focus, sets communication mode and prefers a
connected Bluetooth headset (SCO/HFP for the earbud mic), falling back to the
phone speaker.

The diagnostics plugin is still used for route inspection, mic probes and test
tones, but it does **not** request audio focus while a live session is active —
doing so can block LiveKit's hand-off.

The app requests microphone permission and, on Android 12+, Bluetooth permission
before connecting. Do not assume the earbud microphone is active just because
output is on Bluetooth; surface Android's real input route in
**Device → Audio diagnostics**.

## Barge-in

LiveKit's VAD handles natural barge-in. The UI also has an explicit
**Interrupt AUREL** action that publishes `{"type":"interrupt"}` on the
`aurel.control` data topic; the agent calls `session.interrupt(force=True)`.
Both paths stop queued agent speech and return the session to listening.

## What is now wired

- Text chat calls `POST /v1/chat`.
- Voice notes record a native 16 kHz WAV, upload to `POST /v1/transcribe`, show
  an editable Sarvam transcript and delete the WAV after save/discard.
- Translation, summaries, briefings and read-aloud call `/v1/translate`,
  `/v1/summarize`, `/v1/briefing` and `/v1/tts`.
- Supabase Auth email/password is proxied by the backend; guests still use the
  `X-Aurel-Device` header.
- Monthly voice, text and transcription quotas are checked before provider calls
  and returned by `/v1/usage`.
- Google Play subscription verification is implemented in `POST
  /v1/billing/verify`; it needs Play Console products and a service-account JSON.
- The client may display usage, but never acts as the source of truth.

## What remains

1. Add cloud CRUD/sync for conversations, memories and notes.
2. Deploy the backend and agent so the phone does not need a PC nearby, and use
   HTTPS.
3. Add calendar/weather/news sources for briefings with explicit consent and
   source/freshness labels.
4. Add foreground-service/notification handling for locked-screen sessions and
   scheduled reminders.
5. Move refresh tokens to platform secure storage and add account-deletion/data
   export endpoints.
6. Complete the physical TWS test matrix (see below).

## Test matrix

Run the real implementation on at least:

- Two generic TWS models.
- A Bluetooth neckband/headset.
- Phone speaker and wired headset.
- TWS connected before launch, during a session, and disconnected mid-session.
- Incoming call, alarm, notification ducking, network loss, app background/lock
  and battery saver.

Record time-to-first-audio, disconnect rate, interrupt success rate and cost per
voice minute. Those numbers decide whether custom hardware is justified.

The current automated check is `backend/test_live_session.py`; the physical
checklist is `docs/real-device-test.md`.
