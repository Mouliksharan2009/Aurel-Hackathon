import 'package:aurel/core/aurel_languages.dart';
import 'package:aurel/features/voice/voice_lifecycle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AurelLanguages', () {
    test('maps display names and short codes to spoken codes', () {
      expect(AurelLanguages.code('English'), 'en-IN');
      expect(AurelLanguages.code('Hindi'), 'hi-IN');
      expect(AurelLanguages.code('Tamil'), 'ta-IN');
      expect(AurelLanguages.code('hi'), 'hi-IN');
      expect(AurelLanguages.code('EN_in'), 'en-IN');
      expect(AurelLanguages.code('or-IN'), 'od-IN');
    });

    test('falls back instead of starting an unsupported voice model', () {
      expect(AurelLanguages.code('Spanish'), 'en-IN');
      expect(AurelLanguages.code('de-DE'), 'en-IN');
      expect(AurelLanguages.code(null), 'en-IN');
      expect(AurelLanguages.supportsCode('es-ES'), isFalse);
    });

    test('names round-trip for the whole supported catalog', () {
      for (final language in AurelLanguages.supported) {
        expect(AurelLanguages.code(language.name), language.code);
        expect(AurelLanguages.name(language.code), language.name);
        expect(AurelLanguages.supportsCode(language.code), isTrue);
      }
    });
  });

  group('VoiceLifecycle', () {
    test('normal turn: listen, speak, think, answer, settle', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      expect(lifecycle.phase, VoicePhase.connecting);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: true,
        hasConversation: false,
      );
      expect(lifecycle.phase, VoicePhase.listening);

      lifecycle.userSpeechStarted();
      expect(lifecycle.phase, VoicePhase.speechDetected);

      lifecycle.userSpeechEnded();
      expect(lifecycle.phase, VoicePhase.processing);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.thinking,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.generatingResponse);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.speaking);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.resumingListening);

      lifecycle.playbackSettled();
      expect(lifecycle.phase, VoicePhase.listening);
    });

    test('accepted barge-in moves through candidate, processing, interrupted', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );

      lifecycle.userSpeechStarted();
      expect(lifecycle.phase, VoicePhase.interruptionCandidate);

      lifecycle.userSpeechEnded();
      expect(lifecycle.phase, VoicePhase.processing);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.thinking,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.interrupted);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.speaking);
    });

    test('rejected interruption resumes the same answer', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      lifecycle.userSpeechStarted();
      expect(lifecycle.phase, VoicePhase.interruptionCandidate);

      lifecycle.interruptionCandidateRejected();
      expect(lifecycle.phase, VoicePhase.speaking);
    });

    test('manual interrupt silences then returns to listening', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      lifecycle.manualInterrupt();
      expect(lifecycle.phase, VoicePhase.interrupted);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.resumingListening);

      lifecycle.playbackSettled();
      expect(lifecycle.phase, VoicePhase.listening);
    });

    test('muting never stops the agent answer from being represented', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.setMuted(true);
      expect(lifecycle.phase, VoicePhase.muted);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.speaking);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: true,
        hasConversation: true,
      );
      lifecycle.playbackSettled();
      expect(lifecycle.phase, VoicePhase.muted);
    });

    test('recovery returns to listening from the connected agent state', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.applyAgentTurn(
        VoiceAgentTurn.speaking,
        connected: true,
        hasConversation: true,
      );
      lifecycle.beginRecovery('network lost');
      expect(lifecycle.phase, VoicePhase.recovering);

      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: true,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.listening);
    });

    test('disconnected agent state never produces a listening state', () {
      final lifecycle = VoiceLifecycle();
      lifecycle.start();
      lifecycle.applyAgentTurn(
        VoiceAgentTurn.listening,
        connected: false,
        hasConversation: true,
      );
      expect(lifecycle.phase, VoicePhase.connecting);
    });
  });

  group('InterruptionGate', () {
    test('requires sustained speech above the audio floor', () {
      final gate = InterruptionGate(
        minSpeech: const Duration(milliseconds: 800),
        minAudioLevel: 0.02,
      );
      final start = DateTime(2026, 1, 1, 12);

      expect(
        gate.update(speaking: true, audioLevel: 0.04, now: start),
        isFalse,
      );
      expect(
        gate.update(
          speaking: true,
          audioLevel: 0.04,
          now: start.add(const Duration(milliseconds: 500)),
        ),
        isFalse,
      );
      expect(
        gate.update(
          speaking: true,
          audioLevel: 0.04,
          now: start.add(const Duration(milliseconds: 850)),
        ),
        isTrue,
      );
    });

    test('a quiet click or a pause resets confirmation', () {
      final gate = InterruptionGate(
        minSpeech: const Duration(milliseconds: 800),
        minAudioLevel: 0.02,
      );
      final start = DateTime(2026, 1, 1, 12);

      gate.update(speaking: true, audioLevel: 0.04, now: start);
      expect(
        gate.update(
          speaking: true,
          audioLevel: 0.004,
          now: start.add(const Duration(milliseconds: 900)),
        ),
        isFalse,
      );
      expect(
        gate.update(
          speaking: true,
          audioLevel: 0.04,
          now: start.add(const Duration(milliseconds: 950)),
        ),
        isFalse,
      );
      gate.reset();
      expect(
        gate.update(
          speaking: true,
          audioLevel: 0.04,
          now: start.add(const Duration(seconds: 2)),
        ),
        isFalse,
      );
    });
  });
}
