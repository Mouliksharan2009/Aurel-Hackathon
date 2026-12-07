import 'dart:async';

/// Explicit live-conversation states. The audio pipeline and the UI both read
/// this state machine so microphone, STT, playback and interruption decisions
/// cannot drift into contradictory combinations.
enum VoicePhase {
  idle,
  connecting,
  listening,
  speechDetected,
  processing,
  generatingResponse,
  speaking,
  interruptionCandidate,
  interrupted,
  resumingListening,
  recovering,
  muted,
  error,
  ended,
}

/// The agent's conversational state reported by LiveKit.
enum VoiceAgentTurn { initializing, idle, listening, thinking, speaking }

typedef VoiceTransition = void Function(
  VoicePhase from,
  VoicePhase to,
  String reason,
);

/// Pure state machine for the live voice screen.
///
/// Normal STT is not a client concern: LiveKit's agent pipeline holds STT
/// events while the agent is speaking and only releases them after the
/// adaptive interruption detector accepts a genuine user barge-in. This class
/// mirrors those authoritative transitions without ever disabling the
/// microphone for ordinary turns.
class VoiceLifecycle {
  VoiceLifecycle({this.onTransition});

  final VoiceTransition? onTransition;

  VoicePhase _phase = VoicePhase.idle;
  bool _muted = false;
  bool _hasConversation = false;
  bool _userOverlappedAgent = false;

  VoicePhase get phase => _phase;
  bool get muted => _muted;
  bool get hasConversation => _hasConversation;

  bool get isAgentSpeaking =>
      _phase == VoicePhase.speaking || _phase == VoicePhase.interruptionCandidate;

  bool get isLive =>
      _phase == VoicePhase.listening ||
      _phase == VoicePhase.speechDetected ||
      _phase == VoicePhase.processing ||
      _phase == VoicePhase.generatingResponse ||
      _phase == VoicePhase.speaking ||
      _phase == VoicePhase.interruptionCandidate ||
      _phase == VoicePhase.interrupted ||
      _phase == VoicePhase.resumingListening;

  void _set(VoicePhase next, String reason) {
    if (_phase == next) return;
    final previous = _phase;
    _phase = next;
    onTransition?.call(previous, next, reason);
  }

  void start() {
    _userOverlappedAgent = false;
    _hasConversation = false;
    _set(VoicePhase.connecting, 'session start');
  }

  void sessionStarted({required bool muted}) {
    _muted = muted;
    _set(muted ? VoicePhase.muted : VoicePhase.listening, 'session connected');
  }

  void setMuted(bool value) {
    _muted = value;
    if (value) {
      if (_phase == VoicePhase.connecting ||
          _phase == VoicePhase.listening ||
          _phase == VoicePhase.speechDetected ||
          _phase == VoicePhase.processing ||
          _phase == VoicePhase.resumingListening) {
        _set(VoicePhase.muted, 'microphone muted');
      }
    } else if (_phase == VoicePhase.muted) {
      _set(VoicePhase.listening, 'microphone unmuted');
    }
  }

  /// Called when the local participant is confirmed as an active speaker.
  void userSpeechStarted() {
    switch (_phase) {
      case VoicePhase.speaking:
        _userOverlappedAgent = true;
        _set(VoicePhase.interruptionCandidate, 'user speech over agent');
      case VoicePhase.listening:
      case VoicePhase.resumingListening:
        _set(VoicePhase.speechDetected, 'user speech detected');
      case VoicePhase.interrupted:
        _set(VoicePhase.speechDetected, 'user resumed speaking');
      default:
        break;
    }
  }

  /// Called when local speech activity has stopped.
  void userSpeechEnded() {
    if (_phase == VoicePhase.speechDetected ||
        _phase == VoicePhase.interruptionCandidate) {
      _set(VoicePhase.processing, 'user finished speaking');
    }
  }

  /// A short noise/echo burst was rejected before it became a candidate.
  void interruptionCandidateRejected() {
    if (_phase == VoicePhase.interruptionCandidate) {
      _userOverlappedAgent = false;
      _set(VoicePhase.speaking, 'interruption candidate rejected');
    }
  }

  void manualInterrupt() {
    if (_phase == VoicePhase.speaking ||
        _phase == VoicePhase.interruptionCandidate ||
        _phase == VoicePhase.generatingResponse) {
      _userOverlappedAgent = true;
      _set(VoicePhase.interrupted, 'manual interrupt');
    }
  }

  void applyAgentTurn(
    VoiceAgentTurn turn, {
    required bool connected,
    required bool hasConversation,
  }) {
    _hasConversation = _hasConversation || hasConversation;
    if (!connected) return;

    switch (turn) {
      case VoiceAgentTurn.speaking:
        _userOverlappedAgent = false;
        _set(VoicePhase.speaking, 'agent speaking');
      case VoiceAgentTurn.thinking:
        if (_userOverlappedAgent) {
          _set(VoicePhase.interrupted, 'barge-in accepted');
        } else {
          _set(VoicePhase.generatingResponse, 'agent generating response');
        }
      case VoiceAgentTurn.listening:
        if (_phase == VoicePhase.speechDetected) {
          // The local speaker is still talking; wait for the active-speaker
          // event to close the turn instead of flipping to listening early.
          return;
        }
        if (_phase == VoicePhase.speaking ||
            _phase == VoicePhase.interruptionCandidate ||
            _phase == VoicePhase.interrupted ||
            _phase == VoicePhase.generatingResponse ||
            _phase == VoicePhase.processing) {
          _set(VoicePhase.resumingListening, 'agent playback finished');
        } else {
          _set(
            _muted ? VoicePhase.muted : VoicePhase.listening,
            _phase == VoicePhase.recovering ? 'recovered' : 'agent listening',
          );
        }
      case VoiceAgentTurn.initializing:
        // Keep the existing state; the agent is still waking up.
        return;
      case VoiceAgentTurn.idle:
        if (_phase == VoicePhase.ended || _phase == VoicePhase.speechDetected) {
          return;
        }
        _set(
          _muted ? VoicePhase.muted : VoicePhase.listening,
          'agent ready',
        );
    }
  }

  /// Playback has stopped and the output device has had a moment to drain.
  void playbackSettled() {
    if (_phase == VoicePhase.resumingListening ||
        _phase == VoicePhase.interrupted) {
      _userOverlappedAgent = false;
      _set(
        _muted ? VoicePhase.muted : VoicePhase.listening,
        'playback settled',
      );
    }
  }

  void beginRecovery(String reason) {
    if (_phase == VoicePhase.ended || _phase == VoicePhase.error) return;
    _set(VoicePhase.recovering, reason);
  }

  void recoverySucceeded({required bool muted}) {
    _muted = muted;
    _userOverlappedAgent = false;
    _set(muted ? VoicePhase.muted : VoicePhase.listening, 'recovered');
  }

  void fail(String reason) {
    _set(VoicePhase.error, reason);
  }

  void end() {
    _set(VoicePhase.ended, 'session ended');
  }

  void backToIdle() {
    _userOverlappedAgent = false;
    _set(VoicePhase.idle, 'session reset');
  }
}

/// Debounces active-speaker signals so a click, keyboard tap or one-word
/// background noise cannot even enter the interruption-candidate state.
class InterruptionGate {
  InterruptionGate({
    this.minSpeech = const Duration(milliseconds: 800),
    this.minAudioLevel = 0.02,
  });

  final Duration minSpeech;
  final double minAudioLevel;

  DateTime? _speechStartedAt;

  bool update({
    required bool speaking,
    required double audioLevel,
    required DateTime now,
  }) {
    if (!speaking || audioLevel < minAudioLevel) {
      _speechStartedAt = null;
      return false;
    }
    _speechStartedAt ??= now;
    return now.difference(_speechStartedAt!) >= minSpeech;
  }

  void reset() {
    _speechStartedAt = null;
  }
}

/// Small helper that owns the single short timer used to let the remote audio
/// device drain after LiveKit reports that playout finished.
class PlaybackSettleGate {
  PlaybackSettleGate({this.settle = const Duration(milliseconds: 180)});

  final Duration settle;
  Timer? _timer;

  void schedule(void Function() onSettled) {
    _timer?.cancel();
    _timer = Timer(settle, onSettled);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
