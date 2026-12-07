# AUREL Eyes — on-device camera assistant

AUREL Eyes is the blind/low-vision camera mode inside AUREL. It is built to work
without a cloud vision service or per-request cost.

## What runs on the phone

- CameraX preview and analysis (back camera, 4:3).
- MediaPipe Object Detector with the EfficientDet‑Lite0 int8 COCO model.
- A lightweight IoU tracker and scene graph with bearing, estimated distance,
  direction, height zone and stability.
- ML Kit Text Recognition v2 (Latin + Devanagari) for signs, labels and notes.
- ML Kit Barcode Scanning for QR/EAN/UPC/Code‑128.
- Android `TextToSpeech` for spoken answers.
- Android `SpeechRecognizer` for hands-free commands, preferring offline
  recognition when the device has an offline language pack.
- Native stereo earcons and haptics for Find mode.
- A local rule-based question router. There is no LLM call for vision answers.

No camera frame, OCR text, scene graph or voice transcript is uploaded by this
feature. The existing AUREL chat/translation/voice features are unchanged.

## Commands

Tap **Ask** and say, or type in the question sheet:

- “What is in front of me?”
- “Describe more.”
- “Find my phone.”
- “Where is the chair?” / “How far is the chair?”
- “Is there a bottle?”
- “How many people?”
- “Read this.” / “What does it say?”
- “Scan a barcode.”
- “Torch on.” / “Torch off.”
- “Is it clear?” — AUREL refuses to guarantee a safe path.
- “Repeat.”
- “Stop.”

The **Find** button opens a target picker. AUREL pans a tone and pulses haptics
toward the target, then says when it is close.

**Explore** announces new nearby objects at a controlled rate. It is deliberately
throttled so it does not talk over the user.

## Distance honesty

Distances are estimated from the object bounding box, the camera focal length and
conservative real-world size priors. They are **not** survey measurements and are
not ARCore depth. AUREL shows and speaks ranges when confidence is low.
EfficientDet‑Lite0 runs through CameraX; ARCore cannot share the same camera
session, so this build does not claim metric AR depth.

Accuracy is best for people, chairs, tables, bottles, cups, laptops, phones and
doors-adjacent common furniture at roughly 0.5–5 m. Very small or partially
occluded objects will be less accurate.

## What is not supported honestly

The COCO model does **not** contain door, stairs, curb, pothole, pole, keys,
currency or medicine. This build therefore does not invent those detections.
Currency and medicine labels can be read through OCR, but are not authenticated
or medically interpreted. A custom on-device detector and a labelled Indian
dataset are required before those semantic classes can be shipped safely.

The app also does not provide navigation, street-crossing advice, face
recognition, identity, emotion, age or gender inference.

## Accessibility notes

- Controls have semantic labels.
- Speech stays centred; earcons carry direction.
- The last answer is announced as a live region.
- Screen is kept on while AUREL Eyes is open.
- The phone is locked to portrait while the camera preview is open.
- If TTS is unavailable, replies are still written to the screen and log.

## Build and install

```powershell
flutter build apk --debug --target-platform android-arm64
adb -s 4ac4a06f install -r --user 0 build\app\outputs\flutter-apk\app-arm64-v8a-debug.apk
adb -s 4ac4a06f shell pm grant ai.aurel.aurel android.permission.CAMERA
adb -s 4ac4a06f shell pm grant ai.aurel.aurel android.permission.RECORD_AUDIO
adb -s 4ac4a06f shell am start -n ai.aurel.aurel/.MainActivity
```

If the device is low on storage, run `adb shell pm trim-caches 8G` before
installing. The model is bundled in the APK; no first-run download is required.

## Test checklist

1. Camera permission denied → actionable error with Open settings.
2. Camera opens in under 3 s; detector status becomes ready.
3. Scan with one chair at 1–2 m → label, direction, plausible distance.
4. Move the phone slowly → tracks remain stable and do not chatter.
5. Read a printed English sign → exact text read aloud.
6. Read a Hindi/Devanagari label → text read aloud.
7. Scan an EAN/QR barcode → value read aloud.
8. Find a phone → panned cue and haptic pulse; close-range lock.
9. Explore → no more than one new-object announcement every ~3.5 s.
10. Low light → low-light warning; torch toggle works.
11. Ask “is it clear?” → no safety guarantee.
12. Turn off Wi-Fi/data → local features still work; no network error.
13. Screen off/background → camera releases.
14. TalkBack → every control is announced and reachable.
15. Battery/thermal → record 10-minute drain and device temperature.
