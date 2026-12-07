# AUREL physical-device test result

## Device

- Model: OnePlus CPH2613
- Android: 16 (SDK 36)
- Build: AUREL `0.1.0` debug APK
- Backend: local PC, `adb reverse tcp:8000 tcp:8000`
- Package: `ai.aurel.aurel`

## What passed

- APK installed and launched on the phone.
- App connected to the local backend over `adb reverse`.
- Home screen reported the Bluetooth route (`A2DP + HFP`) and **LIVE VOICE**.
- Text chat reached the backend and displayed **LIVE · SARVAM + DEEPSEEK**.
- Live voice session connected to LiveKit.
- Android confirmed the live audio route:

```text
Active communication device: role:output type:bt_sco name:CPH2613
Bluetooth SCO on, requested: true, applied: true
mScoAudioState: SCO_STATE_ACTIVE_INTERNAL
```

- AUREL greeted through the live session and replied to transcribed speech.
- The user confirmed hearing AUREL **in the earbuds**, not the phone speaker.
- Live transcripts populated from real microphone/STT audio.
- The live screen now shows “I’m listening” once connected instead of staying on “Connecting.”
- Voice-note recording produced a real 16 kHz WAV and Sarvam returned a transcript.
- Transcript usage and voice-session usage were recorded server-side.

## Safety fix found during testing

The phone was on an active cellular call during one voice-note test. The recorder
captured call audio. That test transcript was deleted from the app immediately.

A native call-state guard was added afterwards:

- Voice notes, translation recording and live sessions are blocked when Android
  reports `MODE_IN_CALL` or `MODE_RINGTONE`.
- A recording is stopped and its partial WAV is deleted if a call starts.
- A call-active attempt now shows a clear error instead of opening the mic.

## Live interpreter verification (30 November 2026)

The production interpreter path was exercised with real LiveKit Cloud rooms,
real Sarvam streaming STT, real DeepSeek context translation and the real
`aurel-translate` agent. The synthetic client published synthesized speech as a
LiveKit microphone track and received the same data packets the Flutter screen
consumes.

### One-phone mode

- Telugu speech was detected, transcribed and routed outbound to English:
  `మార్కెట్ దగ్గర ఉన్న రైల్వే స్టేషన్ ఎక్కడ?` → `Where is the railway station near the market?`
- English speech in the same room was detected after the auto-LID reset and
  routed inbound to Telugu: `It is just behind the vegetable market.` →
  `అది కూరగాయల మార్కెట్ వెనుకనే ఉంది.`
- The second turn confirmed that Sarvam's sticky auto-LID is reset after each
  final transcript; without the reset, English was transcribed in Telugu script
  and routed in the wrong direction.
- Interim partials, final segments, direction and target language were delivered
  as routed LiveKit data packets.

### Two-phone mode

Two synthetic participants joined the same room with per-person metadata:

- Person A (Telugu) received a self/outbound turn targeted at English.
- Person B (English) received that turn as a peer/inbound English translation.
- Person B (English) received a self/outbound turn targeted at Telugu.
- Person A (Telugu) received that turn as a peer/inbound Telugu translation.

`backend/test_translation_duo.py` passed its routing assertions. The production
join endpoint itself requires Supabase-authenticated users; that endpoint was
not exercised with two real Supabase accounts because only one test identity was
available.

### Physical Android run (same day)

The built APK, SHA-256
`7DD48091DA7B267E31860A844DB469CB0758B2A0647E64EAA40A284EBE9DFF84`, was
installed on the OnePlus CPH2613 over USB after `adb reverse tcp:8000 tcp:8000`.

- The new **Translate** quick action opened the interpreter setup screen.
- Selecting **One phone**, Telugu for the owner and English for the other
  person, started a real `aurel-translate` room.
- The screen reached **LIVE · SPEAK NATURALLY** with the microphone active.
- A live two-way conversation produced multiple translated segments in both
  directions, including:
  - Telugu speech → English translation.
  - English speech → Telugu translation.
- The screen showed the original, the translation, the direction and whether the
  segment was live, finalized or marked uncertain.
- Turning on **Audio** produced real calls to `/v1/translate/tts`; the phone
  reported an active `bt_a2dp` route while those calls completed.
- Ending the conversation released the microphone, deleted the LiveKit room and
  showed the duration/turn summary.
- The backend recorded 12 `translate` usage events for the test user across the
  physical sessions.

The assistant did not independently audition the earbud output, so "the
translated voice was heard in the earbuds" remains a user confirmation rather
than an automated claim. Bluetooth disconnect/reconnect mid-session and a
two-phone run with two real Supabase accounts are still pending.

## Still to confirm manually

- A clean, intentional English phrase spoken through the earbuds and a clean
  assistant reply in a quiet room. The automated run confirmed the `bt_sco`
  route, real STT and user-confirmed earbud output, but the room had background
  speech at the moment of the spoken check.
- The same test with a second TWS model/neckband.
- Play Billing on a Play internal-testing track. Billing is intentionally not
  configured yet; the app shows **BILLING SETUP** and a debug-only activation.
- Locked-screen/foreground-service behavior and incoming-call interruption
  during an active session.

## Notes

- The device was nearly full; `pm trim-caches 4G` was needed before installation.
- A test-device Plus plan was set directly in Postgres to continue testing after
  the free voice allowance was consumed. That is not a real purchase.
- The test earbuds reported the active communication device name as `CPH2613`
  even though the phone model is also CPH2613. The type was `bt_sco`, so the
  app treated it as Bluetooth audio. Verify the actual product name in the
  Device screen on a second TWS model if this matters.
