# AUREL prototype — QA & release gate

This checklist separates what the Flutter prototype proves from what a real audio build must prove.

## Prototype acceptance (this build)

- [x] User can launch from onboarding and choose guest or local email.
- [x] Microphone permission is requested only from an explicit education/action screen; text-only continuation is available.
- [x] AI home shows the best-effort route and never claims a remembered device is connected.
- [x] Voice session has connecting, listening, thinking, speaking, interrupted, muted and error states.
- [x] Barge-in stops output state and returns to listening.
- [x] End-session summary reports duration, turns and transcript retention.
- [x] Session transcript can be saved to history; saving can be disabled before the session.
- [x] Chat streams a reply, increments text usage, and preserves unsent state on empty sends.
- [x] Memory save requires an editable confirmation; edit and delete work; memory can be paused.
- [x] Voice note records (simulated), stops, reviews, retries and saves an editable transcript.
- [x] Translation labels machine output and makes its demo phrasebook explicit.
- [x] Summary marks AI generation and saves to notes.
- [x] Briefing preview states that weather/news are not connected.
- [x] Sound/EQ copy makes clear that the profile is app-level only.
- [x] Native Android route detection, Bluetooth profile state, real mic-level probe and test tone.
- [x] Device capabilities distinguish supported, best-effort and unavailable.
- [x] Diagnostics has separate permission, input, level, output and service checks, plus copyable route report.
- [ ] Physical TWS route verification on at least two models (requires connected Android phone).
- [x] AI Plus is a no-charge demo; basic earbud/app surfaces remain available.
- [x] Usage is labelled demo/local and bounded; no unlimited promise.
- [x] Account and content deletion are reachable from Settings and Privacy.
- [x] Dark and light themes render at 430×932 and 360×800 logical pixels.
- [x] Release web build compiles; Android debug build compiles with the pinned plugin set.
- [x] Unit tests cover translation, summarization, response style, memory lifecycle, usage caps and reminders.

## Real audio release gate (not yet built)

- [ ] LiveKit token endpoint with authentication, TTL, room scoping and rate limits.
- [ ] Real microphone capture and explicit foreground behaviour.
- [ ] Audio focus, call/alarm interruption and route-change observation.
- [ ] Verified input route across two generic TWS models plus a neckband.
- [ ] Barge-in that flushes provider audio queues and cancels the server response.
- [ ] Mic released on end, background, lock and app termination paths.
- [ ] Tested speaker fallback when Bluetooth is unavailable.
- [ ] Server-side usage metering and entitlement validation.
- [ ] Play Billing purchase and restore behind a compliant test flow.
- [ ] Raw-audio retention setting, encrypted storage and verified deletion.
- [ ] Backend account deletion, data export and provider retention review.
- [ ] Measured median/p90 time-to-first-audio, disconnect rate, interrupt success rate and cost per minute.
- [ ] Privacy policy, terms, account recovery and support paths before public launch.

## Test matrix to run before hardware spend

| Environment | Why |
| --- | --- |
| Two generic TWS models | Different mic/route behaviour |
| Bluetooth neckband/headset | Different hands-free profile |
| Phone speaker / wired headset | Fallback quality |
| TWS connected before launch | Route discovery |
| TWS connected mid-session | Session continuity |
| TWS disconnected mid-session | Failure handling |
| Incoming call / alarm | Audio focus |
| Network loss / slow network | Reconnect and latency |
| App background / screen lock | Foreground and mic lifecycle |
| Battery saver | OS restrictions |
| Repeated barge-ins | Queue flushing |
| Usage limit reached | Entitlement enforcement |
| Account deletion | Data lifecycle |

## Interpreting prototype metrics

Track successful session start rate, median/p90 time to first AI audio, disconnect rate, interrupt success rate, average session length, notes completed, memories saved/revisited, weekly returning testers and AI cost per active user. Do not collect audio or transcript content just for analytics.
