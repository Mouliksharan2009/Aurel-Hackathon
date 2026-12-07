# AUREL backend + live voice agent

This is the real backend behind the AUREL Android app: voice, text chat,
translation, summaries, briefings, voice-note transcription, Supabase Auth and
server-side usage quotas.

For the public HTTPS API and supervised LiveKit worker deployment, see
[`docs/production-deployment.md`](../docs/production-deployment.md).

## What it does

- Connects to Supabase Postgres through the IPv4 session pooler and creates the
  AUREL schema on startup.
- Issues short-lived LiveKit room tokens with explicit `aurel` agent dispatch.
- Runs the conversational LiveKit agent with:
  - Sarvam `saaras:v4` speech-to-text
  - DeepSeek V4.1 Flash through Sarvam Token Factory
  - Sarvam Bulbul `v3` TTS with the `shubh` speaker
- Runs a separate `aurel-translate` interpreter agent:
  - one streaming Sarvam STT socket per speaker
  - auto-LID with per-utterance re-arming for the single-phone microphone
  - bounded conversation context and DeepSeek translation, with Mayura fallback
  - LiveKit data packets routed to the correct participant
  - client-side Sarvam TTS so each phone keeps its own audio route
- Routes live audio through LiveKit's communication audio session, preferring a
  connected Bluetooth headset and falling back to the phone speaker.
- Provides the live interpreter session API:
  - `POST /v1/translate/session` (one-phone or signed-in two-phone room)
  - `POST /v1/translate/session/join` (8-character code, signed-in)
  - `POST /v1/translate/session/{id}/token` (reconnect token)
  - `POST /v1/translate/session/{id}/end`
  - `POST /v1/translate/tts` (speech for an already-metered live segment)
- Speaks AUREL Eyes answers through Sarvam:
  - `POST /v1/vision/tts` (meters against the voice allowance, not text-chat)
- Provides real text AI and tools:
  - `POST /v1/chat`
  - `POST /v1/translate`
  - `POST /v1/summarize`
  - `POST /v1/briefing`
  - `POST /v1/tts`
  - `POST /v1/transcribe` (multipart WAV upload)
- Proxies Supabase Auth:
  - `POST /v1/auth/signup`
  - `POST /v1/auth/login`
  - `POST /v1/auth/refresh`
  - `GET /v1/auth/me`
  - `POST /v1/auth/logout`
- Enforces monthly voice, text and transcription quotas before provider calls.
- Supports Google Play subscription verification:
  - `POST /v1/billing/verify`
  - `GET /v1/billing/products`
- `/health` reports database, LiveKit, Sarvam, Auth and Billing readiness without
  exposing keys.

Anonymous guests still use the development `X-Aurel-Device` header. Signed-in
users use `Authorization: Bearer <Supabase access token>` and their earbud/chat
data is keyed to the Supabase user ID.

## Start on Windows

From the repository root:

```powershell
# terminal 1
backend\.venv\Scripts\python.exe -m uvicorn main:app --app-dir backend --host 0.0.0.0 --port 8000

# terminal 2
backend\.venv\Scripts\python.exe backend\agent.py dev

# terminal 3
backend\.venv\Scripts\python.exe backend\translation_agent.py dev
```

Or run all three in separate windows:

```powershell
.\backend\start.ps1
```

Keep all processes running while testing the phone. The interpreter room will
show **Opening the interpreter** until the `aurel-translate` worker is registered
with LiveKit.

## Verify without a phone

Live voice (joins a real room, receives agent audio and transcripts):

```powershell
backend\.venv\Scripts\python.exe backend\test_live_session.py
```

Expected ending:

```text
audio frames: ...
transcript segments: ...
PASS: LiveKit agent audio, transcripts and language metadata are flowing.
```

Choose a language with `--language hi-IN` (the same BCP-47 codes the app
`/v1/voice/token` request uses). The test fails if the token endpoint silently
changes the selected language or the agent joins with a different one.

Live interpreter (synthetic phone, real STT/translation/data packets):

```powershell
backend\.venv\Scripts\python.exe backend\test_translation_live.py
```

Two synthetic participants (duo routing without needing a Supabase test
account; the production join endpoint remains Supabase-authenticated):

```powershell
$env:PYTHONPATH = "backend"
backend\.venv\Scripts\python.exe backend\test_translation_duo.py
```

The expected duo output includes an A outbound English segment, a B inbound
English segment, a B outbound Telugu segment and an A inbound Telugu segment.

Text tools and transcription can be checked through `/health`, `/v1/chat`,
`/v1/translate`, `/v1/summarize`, `/v1/briefing`, `/v1/tts` and
`/v1/transcribe`. Guest requests need only the `X-Aurel-Device` header.

Pure routing/language checks run without the network:

```powershell
$env:PYTHONPATH = "backend"
backend\.venv\Scripts\python.exe -m unittest backend\test_interpreter_logic.py -v
backend\.venv\Scripts\python.exe -m unittest backend\test_voice_policy.py -v
```

## Conversational voice reliability

The conversational agent uses one language authority per room:

- `POST /v1/voice/token` normalizes `language` to a Sarvam-supported BCP-47
  code, writes it into room metadata, the agent-dispatch metadata and the
  participant token, and returns the effective code.
- `agent.py` reads that code before creating the session and uses the same
  language for Sarvam STT, Sarvam TTS and the system instructions. The agent
  publishes `aurel.language` as a participant attribute so the phone can show
  the language actually in use.
- Switching language in the live screen sends `aurel.control`
  `{"type":"set_language","language":"..."}`. The agent interrupts the current
  answer, swaps the Sarvam STT/TTS models, updates its instructions and
  confirms in the new language. The selected preference is persisted by the
  app; the LLM is told never to change language on its own.
- Sarvam is the only speech provider in this path: `saaras:v4` streaming STT,
  Bulbul `v3` TTS and the Sarvam Token Factory chat model. There is no second
  conversational provider to disagree with it.

Echo and barge-in use LiveKit's real audio lifecycle rather than microphone
toggling:

- The phone enables WebRTC echo cancellation, noise suppression, AGC and voice
  isolation explicitly on the published microphone track.
- While the agent is speaking, LiveKit's audio recognition holds normal STT
  events instead of feeding them to the LLM. It releases them only after the
  adaptive interruption detector accepts a genuine overlapping user turn.
- Interruptions require a minimum speech duration, a minimum word count and
  adaptive speech classification, with a false-interruption timeout that
  resumes the answer when the sound was noise. Short clicks, keyboard taps,
  traffic and background chatter do not pass the confirmation window.
- AEC warmup suppresses barge-in on the first answer while the phone's echo
  canceller converges. It is a bounded adaptation window, not a delay added to
  every turn.
- The Flutter screen mirrors the same decisions with explicit states:
  connecting, listening, speech detected, processing, generating response,
  speaking, interruption candidate, interrupted, resuming listening,
  recovering, muted and error. It never disables the microphone for ordinary
  TTS, so genuine barge-in remains possible.
- When a genuine interruption is accepted, the previous generation is
  cancelled by the agent, and the phone closes its local playback gate so
  buffered TTS cannot continue. Listening resumes only after the agent reports
  that playout finished, plus a short device-drain window.

Network and audio recovery are event-driven: LiveKit reconnect events restore
the microphone and agent state; a disconnected room or departed agent triggers
a bounded restart that reuses the same backend flow and retries with backoff.
The screen surfaces a reconnecting state instead of ending the session.

## AUREL Eyes spoken answers

Eyes is a blind-first, hold-to-talk flow. Press and hold anywhere on the Eyes
screen, ask a question, then release to send. A quick tap answers what is in
front of the user without opening the microphone. There is no wake word, no
always-on recognizer and no follow-up listening, so recognition cannot loop on
a missed phrase.

The controller closes recognition before any TTS, so the microphone cannot hear
AUREL's own voice. There is no explore/find loop and no spoken low-light or
torch prompt. The native camera engine enables the torch automatically in low
light.

Answers use `POST /v1/vision/tts`, which calls Sarvam Bulbul and records the
estimated spoken seconds as a `vision_tts` usage event against the voice
allowance. If the backend is unreachable the app falls back to Android TTS, so a
blind user still hears the answer.

## How the interpreter routes

### One phone

The phone publishes a single microphone track. The agent uses Sarvam
`language=auto`, compares the final detected language with the configured pair,
and uses the transcript script and the previous turn when detection is
uncertain. Ambiguous turns are marked and are not auto-played. Sarvam's auto-LID
is sticky, so the agent sends the documented `config.update language_code=auto`
after each final to reset it for the next utterance. This is what lets a
Telugu-first conversation switch back to English reliably.

### Two phones

Both phones sign in and join one LiveKit room with an 8-character code. Each
token carries that person's language. The agent uses a fixed-language STT socket
for each speaker and routes the target to the other person's language. The
caller receives their own original plus the translation, and the other person
receives the translation as an inbound segment.

### Privacy and cost

- Raw audio is streamed, never stored.
- Transcript text is not logged; the agent logs only lengths and languages.
  `log_privacy.py` also redacts provider `raw_data`/PII extras if a library emits
  DEBUG records despite the INFO level.
- The code expires after two hours, admits exactly one joiner, and join attempts
  are rate-limited.
- LiveKit tokens are scoped to one room, can publish only microphone/data, and
  cannot subscribe to room audio.
- One provider translation call is made per finalized turn. Bounded context is
  eight turns. The interpreter's TTS endpoint does not add a second database
  round trip because the turn was already metered by the agent.

## Supabase Auth setup

The backend uses the publishable/anon key from `.secrets/aurel.env` to call
Supabase Auth. Your Supabase project must have **Email** auth enabled.

For local development, the email rate limit and confirmation requirement can
get in the way:

1. In Supabase Dashboard → Authentication → Providers → Email, either disable
   **Confirm email** for testing or configure custom SMTP.
2. If confirmations stay on, the app shows “Check your email” after sign-up;
   open the link, then sign in.
3. Never expose the service-role key in the phone app. It is not needed for the
   current auth proxy.

## Google Play Billing setup

1. Create two subscription products in Play Console:
   - `aurel_plus_monthly`
   - `aurel_plus_yearly`
   Change `GOOGLE_PLAY_PRODUCT_IDS` if you use different IDs.
2. Create a Google Cloud service account with access to the Android Publisher
   API, then enable the Android Publisher API for its project.
3. Grant the service account access in Play Console → Setup → API access.
4. Put the JSON path in `GOOGLE_PLAY_SERVICE_ACCOUNT_FILE` (or the JSON itself in
   `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`). Keep it only in `.secrets/aurel.env`.
5. Install the app from a Play internal-testing track. Google Play Billing does
   not complete for a debug APK installed directly from a PC.
6. Sign in to AUREL before subscribing; the purchase is tied to the Supabase
   user and verified on the server before AI Plus is activated.

If billing is not configured, `/v1/billing/products` reports `ready: false` and
the app shows a debug-only local activation option. No real charge is made.

## Quotas

Defaults are in `config.py` and can be overridden in `.secrets/aurel.env`:

| Plan | Voice / month | Text requests / month | Transcription / month |
| --- | --- | --- | --- |
| Free | 1,800 sec | 50 | 600 sec |
| AI Plus | 36,000 sec | 1,000 | 3,600 sec |

The backend checks quota before the provider call and records only successful
requests. Voice usage comes from ended LiveKit sessions; text and transcription
usage come from `aurel_usage_events`. `/v1/usage` returns the authoritative
snapshot used by the app.

## Phone connectivity

### USB (recommended for local development)

```powershell
adb reverse tcp:8000 tcp:8000
```

Then leave the app backend URL as `http://127.0.0.1:8000` (the default).

### Same Wi-Fi

Find the PC IPv4 address:

```powershell
Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '192.168.*' -or $_.IPAddress -like '10.*' }
```

In AUREL go to **Settings → Developer → AUREL backend** and enter:

```text
http://<PC-LAN-IP>:8000
```

Allow Python through Windows Firewall for private networks if prompted.

The Flutter live screen asks for microphone and Bluetooth permission before
connecting. LiveKit owns the Android communication session; do not request audio
focus from the diagnostics plugin while a live session is active. The live
screen publishes a communication-mode microphone track with AEC, noise
suppression, AGC, high-pass filtering and voice isolation enabled. Normal STT
is gated by the agent while it speaks; the microphone itself stays available so
a confirmed barge-in can interrupt the answer.

The interpreter uses the same microphone permission and suppresses the
microphone while phone-speaker playback could be echoed back into the STT
stream. Earbud playback does not require that suppression gate. One-phone mode
uses language, not voice biometrics, to infer who is speaking; ambiguous turns
are marked instead of being played confidently.

## Troubleshooting

- `worker ping timed out waiting for LiveKit pong` in the agent log is a worker
  heartbeat warning. Jobs can still dispatch; restart the agent if the greeting
  stops arriving.
- `503` from `/v1/voice/token` means the database, LiveKit or Sarvam checks in
  `/health` are not all green.
- `429` with `code: quota_exceeded` means the server-side allowance is used up.
  It is not a client bug; wait for the monthly reset or use a Plus account.
- If the phone cannot reach the backend, verify `adb reverse tcp:8000 tcp:8000`
  or use the PC LAN IP in **Settings → Developer → AUREL backend**.

## Production note

This setup runs the API and agent on the development PC. For real use away from
that PC, deploy the FastAPI service and the LiveKit agent to a server or LiveKit
Cloud, expose the API over HTTPS, point the app at it from
**Settings → Developer → AUREL backend**, and use Supabase Auth. The agent must
be reachable by LiveKit Cloud; a laptop that sleeps will drop live calls.

## Security notes

- `.secrets/aurel.env` is gitignored. Never put these values in the APK.
- `SUPABASE_SERVICE_ROLE_KEY` is only for server-side admin jobs. The current
  backend does not need it.
- Device-ID guest auth is a development convenience, not production auth.
- The Android manifest currently permits cleartext HTTP for local LAN testing.
  Remove `usesCleartextTraffic="true"` and use HTTPS before release.
- The database password shared during development should be rotated after
  testing.
- The Google Play service-account JSON is a server secret. Never ship it in the
  app or commit it.

## Useful checks

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
Invoke-RestMethod http://127.0.0.1:8000/v1/config
Invoke-RestMethod http://127.0.0.1:8000/v1/billing/products
```

```powershell
backend\.venv\Scripts\python.exe -c "import sys; sys.path.insert(0,'backend'); import db; print(db.quota_status('dev_phone_test_002'))"
```
