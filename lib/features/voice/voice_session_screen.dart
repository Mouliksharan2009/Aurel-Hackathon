import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/mock_ai_service.dart';
import '../../core/models.dart';
import '../../core/navigation.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_orb.dart';
import '../../shared/widgets/aur_waveform.dart';

enum _Phase { connecting, listening, thinking, speaking, interrupted, muted, error }

class VoiceSessionScreen extends StatefulWidget {
  const VoiceSessionScreen({super.key});

  @override
  State<VoiceSessionScreen> createState() => _VoiceSessionScreenState();
}

class _VoiceSessionScreenState extends State<VoiceSessionScreen> {
  final _ai = MockAiService();
  final List<VoiceTurn> _completedTurns = [];

  _Phase _phase = _Phase.connecting;
  VoiceTurn? _currentTurn;
  String _revealed = '';
  String _errorMessage = '';
  bool _muted = false;
  bool _showTranscript = true;
  bool _ending = false;
  bool _lastTurnInterrupted = false;

  int _seconds = 0;
  int _turnIndex = 0;
  int _autoTurns = 0;

  Timer? _sessionTimer;
  Timer? _phaseTimer;
  Timer? _wordTimer;
  late final AppController _app;
  bool _sessionStarted = false;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    if (!_app.beginVoiceSession()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showAurToast(context, 'A voice session is already active', icon: Icons.info_outline_rounded);
        popOrGo(context);
      });
      return;
    }
    _sessionStarted = true;
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _phase != _Phase.error) setState(() => _seconds++);
    });
    _phaseTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) _listen(scheduleAuto: true);
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _phaseTimer?.cancel();
    _wordTimer?.cancel();
    if (_sessionStarted) _app.endVoiceSession();
    super.dispose();
  }

  void _listen({bool scheduleAuto = false}) {
    _phaseTimer?.cancel();
    _wordTimer?.cancel();
    setState(() {
      _phase = _muted ? _Phase.muted : _Phase.listening;
      _currentTurn = null;
      _revealed = '';
    });
    if (scheduleAuto && !_muted && _autoTurns < 2) {
      _phaseTimer = Timer(const Duration(milliseconds: 4600), () {
        if (mounted && _phase == _Phase.listening) _simulateTurn();
      });
    }
  }

  void _simulateTurn() {
    if (_phase != _Phase.listening) return;
    _phaseTimer?.cancel();
    final turn = MockAiService.voiceTurns[_turnIndex % MockAiService.voiceTurns.length];
    _turnIndex++;
    _beginTurn(turn);
  }

  void _beginTurn(VoiceTurn turn) {
    _phaseTimer?.cancel();
    _wordTimer?.cancel();
    setState(() {
      _currentTurn = turn;
      _revealed = '';
      _phase = _Phase.thinking;
      _lastTurnInterrupted = false;
    });
    _phaseTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && _phase == _Phase.thinking) _speak();
    });
  }

  void _speak() {
    final turn = _currentTurn;
    if (turn == null) return;
    setState(() => _phase = _Phase.speaking);
    final words = turn.assistant.split(' ');
    var index = 0;
    _wordTimer?.cancel();
    _wordTimer = Timer.periodic(const Duration(milliseconds: 62), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      index++;
      setState(() {
        _revealed = words.take(index).join(' ');
      });
      if (index >= words.length) {
        timer.cancel();
        _phaseTimer?.cancel();
        _phaseTimer = Timer(const Duration(milliseconds: 2200), () {
          if (mounted) _completeTurn();
        });
      }
    });
  }

  void _completeTurn() {
    final turn = _currentTurn;
    if (turn == null) return;
    _completedTurns.add(VoiceTurn(user: turn.user, assistant: _revealed));
    _autoTurns++;
    _currentTurn = null;
    _revealed = '';
    setState(() {
      _phase = _muted ? _Phase.muted : _Phase.listening;
      _lastTurnInterrupted = false;
    });
    if (!_muted && _autoTurns < 2) {
      _phaseTimer = Timer(const Duration(milliseconds: 4700), () {
        if (mounted && _phase == _Phase.listening) _simulateTurn();
      });
    }
  }

  void _interrupt() {
    if (_phase != _Phase.speaking && _phase != _Phase.thinking) return;
    _wordTimer?.cancel();
    _phaseTimer?.cancel();
    final turn = _currentTurn;
    if (turn != null) {
      _completedTurns.add(
        VoiceTurn(
          user: turn.user,
          assistant: _revealed.isEmpty ? '(Response stopped before it played.)' : _revealed,
        ),
      );
    }
    setState(() {
      _phase = _Phase.interrupted;
      _currentTurn = null;
      _revealed = '';
      _lastTurnInterrupted = true;
      _autoTurns++;
    });
    _phaseTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() => _phase = _muted ? _Phase.muted : _Phase.listening);
    });
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    if (_muted) {
      _phaseTimer?.cancel();
      if (_phase == _Phase.listening || _phase == _Phase.interrupted) {
        setState(() => _phase = _Phase.muted);
      }
    } else {
      if (_phase == _Phase.muted) {
        _listen(scheduleAuto: _autoTurns < 2);
      }
    }
  }

  void _simulateDrop() {
    _phaseTimer?.cancel();
    _wordTimer?.cancel();
    setState(() {
      _phase = _Phase.error;
      _errorMessage = 'The realtime connection was interrupted. Microphone capture is paused.';
    });
  }

  void _reconnect() {
    setState(() {
      _phase = _Phase.connecting;
      _errorMessage = '';
    });
    _phaseTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) _listen(scheduleAuto: _autoTurns < 2);
    });
  }

  Future<void> _openTypedFallback() async {
    final controller = TextEditingController();
    await showAurSheet<void>(
      context: context,
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          final aur = context.aur;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Type instead', style: AurType.display(context, size: 30)),
              const SizedBox(height: 8),
              Text(
                'Your typed message joins the same session. AUREL will reply aloud in this demo.',
                style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                style: AurType.sansStyle(context, size: 14),
                decoration: const InputDecoration(hintText: 'What do you want to say?'),
                onChanged: (_) => setSheetState(() {}),
              ),
              const SizedBox(height: 16),
              AurButton(
                label: 'Send to AUREL',
                icon: Icons.arrow_upward_rounded,
                expand: true,
                enabled: controller.text.trim().isNotEmpty,
                onTap: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  Navigator.of(context).pop();
                  _beginTurn(
                    VoiceTurn(
                      user: text,
                      assistant: _ai.replyTo(
                        text,
                        style: context.read<AppController>().settings.responseStyle,
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _endSession() async {
    if (_ending) return;
    _ending = true;
    _sessionTimer?.cancel();
    _phaseTimer?.cancel();
    _wordTimer?.cancel();

    final app = context.read<AppController>();
    final turns = [..._completedTurns];
    if (_currentTurn != null && _revealed.isNotEmpty) {
      turns.add(VoiceTurn(user: _currentTurn!.user, assistant: _revealed));
    }

    app.recordVoiceSession(Duration(seconds: _seconds));
    var saved = false;
    if (app.settings.saveVoiceTranscripts && turns.isNotEmpty) {
      final now = DateTime.now();
      final messages = <Message>[];
      for (final turn in turns) {
        messages.add(
          Message(
            id: newId('msg'),
            role: MessageRole.user,
            content: turn.user,
            createdAt: now,
          ),
        );
        messages.add(
          Message(
            id: newId('msg'),
            role: MessageRole.assistant,
            content: turn.assistant,
            createdAt: now,
          ),
        );
      }
      app.createConversation(
        title: 'Voice session · ${clockLabel(now)}',
        messages: messages,
      );
      saved = true;
    }

    if (!mounted) return;
    final duration = formatDuration(Duration(seconds: _seconds));
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.aur.brass.withValues(alpha: 0.12),
                ),
                child: Icon(Icons.check_rounded, size: 19, color: context.aur.brass),
              ),
              const SizedBox(width: 12),
              Text('Session ended', style: AurType.display(context, size: 31)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Microphone released. No raw audio was stored.',
            style: AurType.sansStyle(context, size: 12.5, color: context.aur.inkMuted, height: 1.5),
          ),
          const SizedBox(height: 18),
          AurCard(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                _SummaryMetric(label: 'Duration', value: duration),
                Container(width: 1, height: 32, color: context.aur.hairline),
                _SummaryMetric(label: 'Turns', value: '${turns.length}'),
                Container(width: 1, height: 32, color: context.aur.hairline),
                _SummaryMetric(label: 'Stored', value: saved ? 'Transcript' : 'Nothing'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AurInfoNote(
            text: saved
                ? 'The text transcript was saved to History according to your setting. Raw audio is not retained.'
                : 'Transcript saving is off, so this session leaves no history behind.',
            icon: Icons.lock_outline_rounded,
            color: context.aur.success,
          ),
          const SizedBox(height: 18),
          AurButton(
            label: 'Done',
            onTap: () => Navigator.of(context).pop(),
            expand: true,
          ),
        ],
      ),
    );
    if (mounted) popOrGo(context, fallback: '/ai');
  }

  Future<void> _showMenu() async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Session', style: AurType.display(context, size: 30)),
          const SizedBox(height: 6),
          Text(
            'Prototype controls for testing the session shell.',
            style: AurType.sansStyle(context, size: 11.5, color: context.aur.inkMuted),
          ),
          const SizedBox(height: 18),
          if (_phase != _Phase.error)
            AurButton(
              label: 'Simulate connection drop',
              icon: Icons.wifi_off_rounded,
              style: AurButtonStyle.secondary,
              onTap: () {
                Navigator.of(context).pop();
                _simulateDrop();
              },
              expand: true,
            )
          else
            AurButton(
              label: 'Reconnect',
              icon: Icons.wifi_rounded,
              style: AurButtonStyle.secondary,
              onTap: () {
                Navigator.of(context).pop();
                _reconnect();
              },
              expand: true,
            ),
          const SizedBox(height: 9),
          AurButton(
            label: _showTranscript ? 'Hide transcript' : 'Show transcript',
            icon: _showTranscript ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              setState(() => _showTranscript = !_showTranscript);
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'End session',
            icon: Icons.call_end_rounded,
            style: AurButtonStyle.danger,
            onTap: () {
              Navigator.of(context).pop();
              _endSession();
            },
            expand: true,
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Demo session · simulated audio and transcripts',
              style: AurType.sansStyle(context, size: 9.5, color: context.aur.inkFaint),
            ),
          ),
        ],
      ),
    );
  }

  OrbState get _orbState {
    return switch (_phase) {
      _Phase.connecting => OrbState.connecting,
      _Phase.listening => _muted ? OrbState.muted : OrbState.listening,
      _Phase.thinking => OrbState.thinking,
      _Phase.speaking => OrbState.speaking,
      _Phase.interrupted => OrbState.interrupted,
      _Phase.muted => OrbState.muted,
      _Phase.error => OrbState.idle,
    };
  }

  void _onOrbTap() {
    switch (_phase) {
      case _Phase.listening:
        _simulateTurn();
      case _Phase.speaking:
      case _Phase.thinking:
        _interrupt();
      case _Phase.muted:
        _toggleMute();
      case _Phase.error:
        _reconnect();
      case _Phase.connecting:
      case _Phase.interrupted:
        break;
    }
  }

  String get _stateTitle => switch (_phase) {
        _Phase.connecting => 'Connecting',
        _Phase.listening => 'I’m listening',
        _Phase.thinking => 'Thinking',
        _Phase.speaking => 'AUREL is speaking',
        _Phase.interrupted => 'Go ahead',
        _Phase.muted => 'Mic is off',
        _Phase.error => 'Session dropped',
      };

  String get _stateCaption => switch (_phase) {
        _Phase.connecting => 'Opening a short-lived voice session…',
        _Phase.listening => 'Speak naturally. Tap the orb to hear a demo turn.',
        _Phase.thinking => 'Turning that into a short answer.',
        _Phase.speaking => 'Tap the orb or the pill below to interrupt.',
        _Phase.interrupted => 'Output stopped. Nothing stale will play.',
        _Phase.muted => 'Unmute when you’re ready.',
        _Phase.error => _errorMessage,
      };

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final app = context.watch<AppController>();
    final route = app.hasDevice
        ? app.device.name.split('·').first.trim().toUpperCase()
        : 'PHONE SPEAKER';

    final turns = <VoiceTurn>[
      ..._completedTurns,
      if (_currentTurn != null)
        VoiceTurn(
          user: _currentTurn!.user,
          assistant: _phase == _Phase.thinking ? '' : _revealed,
        ),
    ];
    final visible = turns.length > 2 ? turns.sublist(turns.length - 2) : turns;

    return AurelScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                GlassIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'End session',
                  size: 40,
                  onTap: _endSession,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: _phase == _Phase.error ? aur.danger : aur.brass,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'AUREL LIVE',
                            style: AurType.label(context, size: 8, letterSpacing: 1.8, color: aur.ink),
                          ),
                          Container(
                            width: 1,
                            height: 10,
                            margin: const EdgeInsets.symmetric(horizontal: 9),
                            color: aur.hairline,
                          ),
                          Text(
                            formatDuration(Duration(seconds: _seconds)),
                            style: AurType.monoStyle(context, size: 10.5, color: aur.inkMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$route  ·  DEMO SESSION',
                        style: AurType.label(context, size: 6.8, letterSpacing: 1.2, color: aur.inkFaint),
                      ),
                    ],
                  ),
                ),
                GlassIconButton(
                  icon: _showTranscript ? Icons.notes_rounded : Icons.notes_outlined,
                  tooltip: _showTranscript ? 'Hide transcript' : 'Show transcript',
                  size: 40,
                  color: _showTranscript ? aur.brass : aur.inkMuted,
                  onTap: () => setState(() => _showTranscript = !_showTranscript),
                ),
                const SizedBox(width: 7),
                GlassIconButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: 'Session menu',
                  size: 40,
                  onTap: _showMenu,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  StatefulOrbSize(
                    child: AurOrb(
                      state: _orbState,
                      size: 250,
                      label: _phase == _Phase.speaking
                          ? 'Tap to interrupt'
                          : (_phase == _Phase.listening ? 'Tap to talk' : null),
                      onTap: _ending ? null : _onOrbTap,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_phase == _Phase.error) ...[
                    AurChip(label: 'RECONNECT NEEDED', color: aur.danger, leadingDot: true),
                    const SizedBox(height: 10),
                    AurButton(
                      label: 'Reconnect',
                      icon: Icons.wifi_rounded,
                      onTap: _reconnect,
                      small: true,
                    ),
                  ] else
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: Column(
                        key: ValueKey(_phase),
                        children: [
                          Text(
                            _stateTitle,
                            textAlign: TextAlign.center,
                            style: AurType.display(context, size: 31, height: 1.02),
                          ),
                          const SizedBox(height: 7),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 330),
                            child: Text(
                              _stateCaption,
                              textAlign: TextAlign.center,
                              style: AurType.sansStyle(
                                context,
                                size: 11.5,
                                color: aur.inkMuted,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_phase == _Phase.speaking) ...[
                    const SizedBox(height: 14),
                    _InterruptPill(onTap: _interrupt),
                  ],
                  if (_lastTurnInterrupted && _phase == _Phase.listening) ...[
                    const SizedBox(height: 12),
                    AurChip(
                      label: 'Output interrupted · listening again',
                      icon: Icons.pan_tool_alt_outlined,
                      color: aur.brass,
                      compact: true,
                    ),
                  ],
                  if (_showTranscript && visible.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _TranscriptCard(turns: visible),
                  ],
                  if (_showTranscript && visible.isEmpty && _phase != _Phase.error) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Your words will appear here, only on this device.',
                      style: AurType.sansStyle(context, size: 10, color: aur.inkFaint),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (_phase == _Phase.listening)
                    Text(
                      'TAP THE ORB TO HEAR A DEMO TURN',
                      style: AurType.label(context, size: 7.1, letterSpacing: 1.3, color: aur.inkFaint),
                    ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: aur.surface.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: aur.hairline.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: aur.isDark ? 0.35 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                _SessionControl(
                  icon: _muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
                  label: _muted ? 'Unmute' : 'Mute',
                  tint: _muted ? aur.danger : aur.inkMuted,
                  onTap: _toggleMute,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: _endSession,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF09A8A), Color(0xFFD96553)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFD96553).withValues(alpha: 0.24),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.call_end_rounded, size: 19, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            'End session',
                            style: AurType.sansStyle(
                              context,
                              size: 13,
                              weight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _SessionControl(
                  icon: Icons.keyboard_alt_outlined,
                  label: 'Type',
                  tint: aur.inkMuted,
                  onTap: _openTypedFallback,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'MIC RELEASED ON END  ·  NO RAW AUDIO RETAINED',
              style: AurType.label(context, size: 6.6, letterSpacing: 1, color: aur.inkFaint),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps the orb from overwhelming short screens.
class StatefulOrbSize extends StatelessWidget {
  const StatefulOrbSize({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final factor = height < 700 ? 0.78 : 1.0;
    return Transform.scale(scale: factor, child: child);
  }
}

class _InterruptPill extends StatelessWidget {
  const _InterruptPill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Material(
      color: aur.brass.withValues(alpha: 0.12),
      shape: StadiumBorder(side: BorderSide(color: aur.brass.withValues(alpha: 0.25))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                child: AurWaveform(
                  height: 15,
                  barCount: 7,
                  barWidth: 2,
                  gap: 2,
                  color: aur.brass,
                  minHeightFactor: 0.2,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Tap to interrupt',
                style: AurType.sansStyle(context, size: 12, weight: FontWeight.w500, color: aur.brassText),
              ),
              const SizedBox(width: 8),
              Icon(Icons.stop_circle_outlined, size: 16, color: aur.brass),
            ],
          ),
        ),
      ),
    );
  }
}

class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.turns});

  final List<VoiceTurn> turns;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 13),
      decoration: BoxDecoration(
        color: aur.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: aur.hairline.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('LIVE TRANSCRIPT', style: AurType.label(context, size: 7.2, letterSpacing: 1.3)),
              const Spacer(),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(color: aur.brass, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                'ON THIS DEVICE',
                style: AurType.label(context, size: 6.8, letterSpacing: 1, color: aur.inkFaint),
              ),
            ],
          ),
          const SizedBox(height: 11),
          ...turns.expand((turn) {
            return [
              Text(
                'YOU',
                style: AurType.label(context, size: 6.8, letterSpacing: 1.2, color: aur.inkFaint),
              ),
              const SizedBox(height: 2),
              Text(
                turn.user,
                style: AurType.sansStyle(context, size: 11.5, color: aur.ink, height: 1.45),
              ),
              const SizedBox(height: 9),
              Text(
                'AUREL',
                style: AurType.label(context, size: 6.8, letterSpacing: 1.2, color: aur.brass),
              ),
              const SizedBox(height: 2),
              if (turn.assistant.isEmpty && identical(turn, turns.last))
                SizedBox(
                  width: 44,
                  child: AurWaveform(
                    height: 13,
                    barCount: 7,
                    barWidth: 2,
                    gap: 2,
                    color: aur.brass,
                    minHeightFactor: 0.2,
                  ),
                )
              else
                Text(
                  turn.assistant,
                  style: AurType.serifText(context, size: 16, height: 1.4),
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 12),
            ];
          }),
        ],
      ),
    );
  }
}

class _SessionControl extends StatelessWidget {
  const _SessionControl({
    required this.icon,
    required this.label,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 62,
        height: 54,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: tint),
            const SizedBox(height: 3),
            Text(
              label,
              style: AurType.sansStyle(context, size: 8.5, color: aur.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AurType.monoStyle(context, size: 13, color: context.aur.ink)),
          const SizedBox(height: 4),
          Text(label.toUpperCase(), style: AurType.label(context, size: 6.8, letterSpacing: 1)),
        ],
      ),
    );
  }
}
