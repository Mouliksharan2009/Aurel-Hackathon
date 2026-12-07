# AUREL Eyes — install and run

## Artifact

- APK: `dist/aurel-0.1-debug-arm64.apk`
- Size: ~148 MB (ARM64 only, no unused ABIs)
- Package: `ai.aurel.aurel`
- Version: 0.1.0+2002
- SHA-256: `2139D8C59AD74AC61AAFB08AC3CCCD0584C895A29FC7B8CA64D412CAC372EB56`

## Install over the existing AUREL install

Keep the existing app data/onboarding. With the phone unlocked and USB debugging on:

```powershell
adb devices
adb -s 4ac4a06f install -r -d --user 0 dist\aurel-0.1-debug-arm64.apk
adb -s 4ac4a06f shell am start -n ai.aurel.aurel/.MainActivity
```

If Android reports low storage:

```powershell
adb -s 4ac4a06f shell pm trim-caches 8G
adb -s 4ac4a06f shell df -h /data
```

If you must uninstall first, camera/microphone permissions will need to be granted
again in Android. The app asks on first use of AUREL Eyes.

## Use

Open **AUREL Eyes** from the home card or quick actions. Hold the phone forward,
roughly chest height. The first screen is the safety note; choose **I understand**.

### Hands-free commands

After AUREL finishes speaking, it automatically opens a short listening window.
You do not need to tap for every command.

- “Scan” / “What’s in front of me?”
- “Explore” / “Stop exploring”
- “Read this”
- “Find my phone” / “Find the chair”
- “How far is the chair?”
- “Torch on” / “Torch off”
- “Settings”
- “Hindi” / “English”
- “Meters” / “Feet”
- “Repeat”
- “Stop”

The **Hands-free follow-up** switch in Settings controls the automatic listening
window. Turn it off if you only want push-to-talk.

## Behavior guarantees

- Fully local vision: no camera frames, OCR text, or scene graphs are uploaded.
- Low-light warning is spoken at most once per camera session.
- Auto-torch never turns itself off and on repeatedly.
- Find mode limits repeated “I lost it” messages and then stops with guidance.
- Detection boxes use smoothed, stable tracks rather than raw per-frame boxes.
- TTS does not repeat the same sentence within a few seconds.

## Known limits

- EfficientDet-Lite0/COCO recognises common objects but not door, stairs, curb,
  pothole, pole, keys, or Indian currency as semantic classes. Currency and
  medicine labels can be read through OCR, but are not authenticated.
- Distances are monocular size-prior estimates, not ARCore metric depth.
- Android speech recognition is provided by the device/Google speech service.
  It may use the network; the camera vision pipeline remains local.
- This is an assistant, not a navigation or street-crossing aid.
