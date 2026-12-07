# AUREL Real TWS + Live Voice Test

This is the physical-device checklist for the real Android audio layer **and**
the live AUREL voice session. The voice path is no longer a demo: it uses LiveKit
Cloud, Sarvam speech-to-text, DeepSeek through Sarvam Token Factory and Sarvam
Bulbul text-to-speech.

## 1. Start the backend first

From the repository root, in two terminals:

```powershell
backend\.venv\Scripts\python.exe -m uvicorn main:app --app-dir backend --host 0.0.0.0 --port 8000
backend\.venv\Scripts\python.exe backend\agent.py dev
```

Confirm the stack before touching the phone:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
backend\.venv\Scripts\python.exe backend\test_live_session.py
```

The smoke test should print `PASS: LiveKit agent audio and transcripts are
flowing.` It joins a real room, receives agent audio and prints live transcript
segments. If this fails, fix the backend before testing the phone.

## 2. Install the APK

The ready-to-install debug build is:

```text
dist/aurel-0.1-debug.apk
```

Install it on the Android phone over USB or by opening the APK on the device.
If you rebuild, the fresh output is
`build/app/outputs/flutter-apk/app-debug.apk`.

## 3. Prepare the earbuds

1. Pair the earbuds in **Android Bluetooth settings**.
2. Make sure **media audio** is enabled for the buds.
3. Enable **hands-free/headset audio for calls** if the earbuds expose it.
4. Open AUREL → **Device** and grant **Bluetooth** access when prompted.
5. Tap **Diagnose** and grant **Microphone** access.

Android needs Bluetooth permission on Android 12+ for the app to see and route
to the headset. The live screen also asks for it before connecting.

## 4. Point the app at the backend

### USB (recommended)

```powershell
adb reverse tcp:8000 tcp:8000
```

Leave the app's backend URL at the default `http://127.0.0.1:8000`.

### Same Wi-Fi

Find the PC IPv4 address:

```powershell
Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '192.168.*' -or $_.IPAddress -like '10.*' }
```

In AUREL go to **Settings → Developer → Live voice backend** and enter:

```text
http://<PC-LAN-IP>:8000
```

Allow Python through Windows Firewall for private networks if prompted.

## 5. Live voice checks

1. Open **Home** and tap **Talk** (or use the mic button in Chat). This opens
   `/live`, not the old demo screen.
2. AUREL connects, the agent joins and greets you through the earbuds.
3. Speak without touching the phone. The live transcript should show your words
   and AUREL's reply.
4. While AUREL is speaking, speak over it or tap **Interrupt AUREL**. The answer
   should stop and the app should return to listening.
5. Tap **Mute**, speak, and confirm nothing is transcribed. Unmute and continue.
6. Tap **End session**. The microphone should be released and a summary sheet
   should show duration, turns and the live room.

### What "working with the earbuds" means

- Output: the greeting and replies come from the earbuds, not the phone speaker.
- Input: Android's active communication device is the headset/SCO microphone.
  The app asks LiveKit to prefer Bluetooth, and LiveKit falls back to the phone
  speaker only when no headset is available.
- The exact route can be checked on **Device → Diagnostics** and in the copied
  report after the session.

Some earbuds expose A2DP output but no HFP input. In that case Android may play
through the earbuds while using the phone mic. The report will show the real
input route rather than pretending the earbud mic is active.

## 6. Native route checks

### Output route

The Device hero should show the active Android route, often the earbud name.
The tag should read **LIVE** and the link should show **A2DP**, **HFP** or
**A2DP + HFP**. Tap **Test sound**; you should hear a real beep.

### Input route

Look at **Input route** in Diagnostics. Android may report the earbud name,
`Bluetooth mic`, `Phone mic` or `Wired mic`. Tap **Input level → Test**, speak,
and watch the meter. The report records the actual route used by the native
`AudioRecord` probe.

### Raw devices

On the Device screen tap **Inspect raw Android audio devices**. This shows the
exact output/input list from `AudioManager`.

### Route changes

While on the Device screen, disconnect one earbud, disconnect both, reconnect,
and start/stop a phone call. The hero and diagnostics should update rather than
showing a stale route.

### Copy report

In Diagnostics tap **Copy report**. It copies the route, input, profile,
permissions and mic-test result. Send that report back with any issue.

## First result

The first automated physical run (OnePlus CPH2613, Android 16) is recorded in
[`device-test-result.md`](device-test-result.md). It confirmed a real LiveKit
voice session, Bluetooth SCO routing, transcripts, text chat and voice-note
transcription, and exposed the call-recording issue that is now guarded.

## 7. Text, notes and tools checks

1. **Chat:** open a conversation, send a message and confirm the meta bar says
   **LIVE** and the reply comes from the backend. If it says **DEMO**, the
   backend is unreachable and the app fell back locally.
2. **Voice note:** record a short note. The app should show **TRANSCRIBING**,
   then a Sarvam transcript. Save it; the WAV is deleted. The note appears in
   Memory → Notes.
3. **Translator:** type a phrase, choose Hindi or Tamil and tap translate. Press
   play and confirm real speech comes through the earbuds.
4. **Summary:** paste text, generate a summary and press play. The result should
   be a backend summary, not the old extractive demo.
5. **Briefing:** choose reminders/notes, generate a briefing and play it. Weather
   remains unavailable and must not be invented.
6. **Accounts:** create an account with a real email. If Supabase confirmation is
   enabled, confirm the email then sign in. Check Settings shows your email and
   **Sign out**.
7. **Quotas:** `/v1/usage` in the app should show the same used/remaining values
   as the backend. When a quota is exhausted, the app shows the backend 429
   message instead of silently switching to a provider.

## 8. What is still incomplete

- Cloud sync for conversations, memories and notes. They remain local to the
  device even when signed in.
- Calendar, weather and news sources for briefings.
- Scheduled reminder notifications and locked-screen foreground audio.
- A production HTTPS deployment. The current backend and agent run on the PC.
- Battery, ANC, transparency, gestures and firmware are not exposed reliably by
  generic TWS. AUREL shows “not reported” rather than inventing values.

## Known Android constraints

- A2DP is output only; the microphone usually rides on HFP/SCO. Some earbuds do
  not advertise an input route until a communication-mode session is requested.
  LiveKit requests communication mode and prefers Bluetooth for the live path.
- Some OEMs override the route and still use the phone mic. The report shows
  that honestly.
- Battery is typically exposed over a proprietary GATT service, not a public
  Android API.
- The current APK allows cleartext HTTP for local testing. Remove
  `usesCleartextTraffic="true"` and use HTTPS before release.
