import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/aurel_device_service.dart';
import '../../core/mock_ai_service.dart';
import '../../core/tts_service.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key});

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  static const _languages = [
    'English',
    'Hindi',
    'Spanish',
    'French',
    'Japanese',
    'Tamil',
    'Telugu',
    'German',
  ];

  static const _languageCodes = {
    'English': 'en-IN',
    'Hindi': 'hi-IN',
    'Spanish': 'es-ES',
    'French': 'fr-FR',
    'Japanese': 'ja-JP',
    'Tamil': 'ta-IN',
    'Telugu': 'te-IN',
    'German': 'de-DE',
  };

  final _input = TextEditingController(
    text: 'Where is the nearest train station?',
  );
  final _tts = TtsService();
  late final AppController _app;
  AurelApiClient? _api;
  String _source = 'Auto-detect';
  String _target = 'Hindi';
  String? _translation;
  String? _error;
  bool _isTranslating = false;
  bool _transcribing = false;
  bool _listening = false;
  bool _isNative = false;
  int _mode = 0;
  Timer? _listenTimer;
  VoiceNoteRecording? _recording;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _isNative = _app.deviceService.isNativeAndroid;
  }

  @override
  void dispose() {
    _input.dispose();
    _listenTimer?.cancel();
    unawaited(_tts.dispose());
    if (_listening) {
      _app.deviceService
          .stopVoiceNoteRecording()
          .then((recording) {
            _app.deviceService.deleteVoiceNoteRecording(recording.path);
          })
          .catchError((_) {});
    }
    super.dispose();
  }

  String _code(String language) => _languageCodes[language] ?? 'en-IN';

  Future<AurelApiClient> _client() async {
    final api = _api ?? await _app.apiForRequest();
    _api = api;
    return api;
  }

  String _errorMessage(Object error) {
    if (error is AurelApiException) return error.message;
    if (error is PlatformException) {
      return error.message ?? 'The recorder returned an error.';
    }
    return 'Could not reach the translation backend. Check the backend URL and try again.';
  }

  Future<void> _deleteRecording() async {
    final recording = _recording;
    _recording = null;
    if (recording != null) {
      await _app.deviceService.deleteVoiceNoteRecording(recording.path);
    }
  }

  Future<void> _pickLanguage({required bool isSource}) async {
    final options = isSource ? ['Auto-detect', ..._languages] : _languages;
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isSource ? 'Source language' : 'Target language',
            style: AurType.display(context, size: 30),
          ),
          const SizedBox(height: 14),
          ...options.map((language) {
            final selected = isSource
                ? _source == language
                : _target == language;
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: AurCard(
                onTap: () {
                  setState(() {
                    if (isSource) {
                      _source = language;
                    } else {
                      _target = language;
                    }
                    _translation = null;
                    _error = null;
                  });
                  Navigator.of(context).pop();
                },
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 13,
                ),
                color: selected
                    ? context.aur.brass.withValues(alpha: 0.08)
                    : null,
                borderColor: selected
                    ? context.aur.brass.withValues(alpha: 0.3)
                    : null,
                child: Row(
                  children: [
                    Text(
                      language,
                      style: AurType.sansStyle(
                        context,
                        size: 13.5,
                        weight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected
                            ? context.aur.brassText
                            : context.aur.ink,
                      ),
                    ),
                    const Spacer(),
                    if (selected)
                      Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: context.aur.brass,
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _swapLanguages() {
    setState(() {
      if (_source == 'Auto-detect') {
        _source = _target;
        _target = 'English';
      } else {
        final temp = _source;
        _source = _target;
        _target = temp;
      }
      _translation = null;
      _error = null;
    });
  }

  Future<void> _translate() async {
    final text = _input.text.trim();
    if (text.isEmpty || _isTranslating) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isTranslating = true;
      _translation = null;
      _error = null;
    });
    try {
      final api = await _client();
      final result = await api.translate(
        text: text,
        targetLanguage: _code(_target),
        sourceLanguage: _source == 'Auto-detect' ? null : _code(_source),
      );
      if (result.usage != null) _app.applyAurelUsage(result.usage!);
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _translation = result.translation;
      });
    } on AurelApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _error = error.message;
      });
      if (error.code == 'quota_exceeded') {
        final go = await showAurConfirm(
          context: context,
          title: 'Text allowance reached',
          message: error.message,
          confirmLabel: 'View plans',
        );
        if (go && mounted) context.push('/subscription');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _error = _errorMessage(error);
      });
    }
  }

  Future<void> _startListening() async {
    if (_listening) {
      await _finishListening();
      return;
    }
    if (_transcribing) return;
    if (!_isNative) {
      setState(() => _listening = true);
      _listenTimer?.cancel();
      _listenTimer = Timer(const Duration(milliseconds: 2600), () {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _input.text =
              MockAiService.translationExamples[DateTime.now()
                      .millisecondsSinceEpoch %
                  MockAiService.translationExamples.length];
        });
        unawaited(_translate());
      });
      return;
    }
    setState(() {
      _listening = true;
      _error = null;
    });
    try {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _error = 'Microphone access is required to speak a translation.';
        });
        return;
      }
      if (await _app.deviceService.isCallActive()) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _error =
              'A phone call is active. End it before recording a translation.';
        });
        return;
      }
      final started = await _app.deviceService.startVoiceNoteRecording();
      if (!started) {
        throw PlatformException(
          code: 'RECORDING_FAILED',
          message: 'The Android recorder did not start.',
        );
      }
      _listenTimer?.cancel();
      _listenTimer = Timer(const Duration(seconds: 20), () {
        if (_listening) unawaited(_finishListening());
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _error = _errorMessage(error);
      });
      showAurToast(context, _error!, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _finishListening() async {
    _listenTimer?.cancel();
    if (!_listening) return;
    setState(() => _listening = false);
    if (!_isNative) return;
    setState(() {
      _transcribing = true;
      _error = null;
    });
    try {
      final recording = await _app.deviceService.stopVoiceNoteRecording();
      _recording = recording;
      final api = await _client();
      final result = await api.transcribe(
        filePath: recording.path,
        durationSeconds: recording.durationSeconds,
      );
      if (result.usage != null) _app.applyAurelUsage(result.usage!);
      await _deleteRecording();
      if (!mounted) return;
      setState(() {
        _input.text = result.transcript;
        _transcribing = false;
      });
      await _translate();
    } catch (error) {
      await _deleteRecording();
      if (!mounted) return;
      setState(() {
        _transcribing = false;
        _error = _errorMessage(error);
      });
      showAurToast(context, _error!, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _playTranslation() async {
    final translation = _translation;
    if (translation == null) return;
    try {
      final api = await _client();
      await _tts.speak(
        api: api,
        app: _app,
        text: translation,
        language: _code(_target),
      );
    } catch (error) {
      if (!mounted) return;
      showAurToast(
        context,
        _errorMessage(error),
        icon: Icons.error_outline_rounded,
      );
    }
  }

  void _saveTranslation() {
    if (_translation == null) return;
    final app = context.read<AppController>();
    app.addNote(
      title: 'Translation · $_target',
      transcript: '${_input.text.trim()}\n\n$_translation',
      duration: Duration.zero,
    );
    showAurToast(
      context,
      'Translation saved to voice notes',
      icon: Icons.check_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Translator',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              AurChip(
                label: _isNative ? 'LIVE · SARVAM' : 'DEMO PHRASEBOOK',
                compact: true,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Text(
                  'SPEAK, THEN HEAR IT BACK',
                  style: AurType.label(context, letterSpacing: 1.8),
                ),
                const SizedBox(height: 13),
                Text(
                  'Say it\nanother way.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 14),
                Text(
                  _isNative
                      ? 'Translate speech or text with the AUREL backend, then play the result through your earbuds. Every result is labelled as machine translation.'
                      : 'The browser preview uses a small demo phrasebook. On Android, translation and speech use the AUREL backend.',
                  style: AurType.sansStyle(
                    context,
                    size: 12,
                    color: aur.inkMuted,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 22),
                _LanguageSelector(
                  source: _source,
                  target: _target,
                  onSource: () => _pickLanguage(isSource: true),
                  onTarget: () => _pickLanguage(isSource: false),
                  onSwap: _swapLanguages,
                ),
                const SizedBox(height: 16),
                AurSegmentedControl<int>(
                  values: const [0, 1],
                  selected: _mode,
                  labelBuilder: (value) => value == 0 ? 'Type' : 'Speak',
                  onChanged: (value) => setState(() {
                    _mode = value;
                    _translation = null;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 18),
                if (_mode == 0) ...[
                  TextField(
                    controller: _input,
                    minLines: 4,
                    maxLines: 8,
                    style: AurType.serifText(context, size: 20, height: 1.4),
                    decoration: const InputDecoration(
                      hintText: 'Type something to translate…',
                      contentPadding: EdgeInsets.all(17),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 26,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: MockAiService.translationExamples.take(4).map((
                        example,
                      ) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _input.text = example;
                                _translation = null;
                                _error = null;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: aur.surface.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: aur.hairline.withValues(alpha: 0.8),
                                ),
                              ),
                              child: Text(
                                example,
                                style: AurType.sansStyle(
                                  context,
                                  size: 9,
                                  color: aur.inkFaint,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ] else
                  _SpeakCard(
                    listening: _listening,
                    transcribing: _transcribing,
                    demo: !_isNative,
                    transcript: _listening ? null : _input.text,
                    onTap: () => unawaited(_startListening()),
                  ),
                const SizedBox(height: 16),
                AurButton(
                  label: 'Translate to $_target',
                  icon: Icons.translate_rounded,
                  loading: _isTranslating || _transcribing,
                  onTap: () => unawaited(_translate()),
                  expand: true,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  AurInfoNote(
                    text: _error!,
                    icon: Icons.info_outline_rounded,
                    color: aur.brass,
                  ),
                ],
                if (_translation != null) ...[
                  const SizedBox(height: 20),
                  _TranslationResult(
                    original: _input.text.trim(),
                    translation: _translation!,
                    target: _target,
                    onCopy: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _translation!),
                      );
                      if (!context.mounted) return;
                      showAurToast(
                        context,
                        'Translation copied',
                        icon: Icons.check_rounded,
                      );
                    },
                    onPlay: () => unawaited(_playTranslation()),
                    onSave: _saveTranslation,
                  ),
                ],
                const SizedBox(height: 20),
                AurCard(
                  padding: const EdgeInsets.all(15),
                  onTap: () => context.push('/tools/interpreter'),
                  child: Row(
                    children: [
                      Icon(
                        Icons.record_voice_over_outlined,
                        size: 19,
                        color: aur.brass,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Live two-way interpreter',
                              style: AurType.sansStyle(
                                context,
                                size: 12.5,
                                weight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Keep talking naturally. AUREL detects both languages, translates in context and can speak each side in the right language.',
                              style: AurType.sansStyle(
                                context,
                                size: 9.5,
                                color: aur.inkMuted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: aur.brass,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AurInfoNote(
                  text: _isNative
                      ? 'Spoken translation records a short WAV, sends it to the backend for transcription, then deletes it. Translation and speech are metered server-side. Don’t record other people without consent.'
                      : 'Don’t record other people without consent. A production translator should make listening state obvious and avoid silently capturing nearby conversation.',
                  icon: Icons.people_outline_rounded,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  const _LanguageSelector({
    required this.source,
    required this.target,
    required this.onSource,
    required this.onTarget,
    required this.onSwap,
  });

  final String source;
  final String target;
  final VoidCallback onSource;
  final VoidCallback onTarget;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Row(
      children: [
        Expanded(
          child: _LangButton(label: 'FROM', value: source, onTap: onSource),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: onSwap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aur.surface,
              border: Border.all(color: aur.hairline),
            ),
            child: Icon(Icons.swap_horiz_rounded, size: 17, color: aur.brass),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _LangButton(label: 'TO', value: target, onTap: onTarget),
        ),
      ],
    );
  }
}

class _LangButton extends StatelessWidget {
  const _LangButton({
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Material(
      color: aur.surface.withValues(alpha: 0.75),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: aur.hairline.withValues(alpha: 0.9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 9, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AurType.label(context, size: 6.5, letterSpacing: 1),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: AurType.sansStyle(
                        context,
                        size: 12.5,
                        weight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 15,
                    color: aur.inkFaint,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeakCard extends StatelessWidget {
  const _SpeakCard({
    required this.listening,
    required this.transcribing,
    required this.demo,
    required this.transcript,
    required this.onTap,
  });

  final bool listening;
  final bool transcribing;
  final bool demo;
  final String? transcript;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
      child: Column(
        children: [
          if (listening)
            AurChip(
              label: 'LISTENING',
              color: aur.danger,
              leadingDot: true,
              pulse: true,
            )
          else if (transcribing)
            AurChip(
              label: 'TRANSCRIBING',
              color: aur.brass,
              compact: true,
              pulse: true,
            )
          else
            AurChip(label: 'READY', color: aur.brass, compact: true),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: transcribing ? null : onTap,
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: listening
                    ? const LinearGradient(
                        colors: [Color(0xFFF09A8A), Color(0xFFD96553)],
                      )
                    : const LinearGradient(
                        colors: [Color(0xFFEBD5A3), Color(0xFFC8A35D)],
                      ),
                boxShadow: [
                  BoxShadow(
                    color: (listening ? aur.danger : aur.brass).withValues(
                      alpha: 0.24,
                    ),
                    blurRadius: 28,
                  ),
                ],
              ),
              child: transcribing
                  ? const Padding(
                      padding: EdgeInsets.all(26),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      listening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 28,
                      color: const Color(0xFF171208),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            transcribing
                ? 'Turning that into text…'
                : (listening
                      ? 'Speak now…'
                      : (demo ? 'Tap to speak a demo phrase' : 'Tap to speak')),
            style: AurType.sansStyle(context, size: 12, color: aur.inkMuted),
          ),
          if (listening) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 34,
              child: AurWaveform(
                height: 32,
                barCount: 25,
                barWidth: 2,
                gap: 3,
                color: aur.brass,
              ),
            ),
          ],
          if (!listening && transcript != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: aur.surfaceHigh.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                transcript!,
                style: AurType.serifText(context, size: 17, height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TranslationResult extends StatelessWidget {
  const _TranslationResult({
    required this.original,
    required this.translation,
    required this.target,
    required this.onCopy,
    required this.onPlay,
    required this.onSave,
  });

  final String original;
  final String translation;
  final String target;
  final VoidCallback onCopy;
  final VoidCallback onPlay;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 14),
      color: aur.brass.withValues(alpha: 0.05),
      borderColor: aur.brass.withValues(alpha: 0.22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('ORIGINAL', style: AurType.label(context, size: 7)),
              const Spacer(),
              AurChip(
                label: 'MACHINE TRANSLATION',
                compact: true,
                color: aur.brass,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            original,
            style: AurType.sansStyle(
              context,
              size: 11.5,
              color: aur.inkMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 13),
          Divider(color: aur.brass.withValues(alpha: 0.15), height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                target.toUpperCase(),
                style: AurType.label(context, size: 7, color: aur.brass),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onPlay,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aur.brass.withValues(alpha: 0.12),
                    border: Border.all(color: aur.brass.withValues(alpha: 0.2)),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 17,
                    color: aur.brass,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            translation,
            style: AurType.serifText(context, size: 25, height: 1.3),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              AurTextAction(
                label: 'Copy',
                icon: Icons.copy_rounded,
                onTap: onCopy,
              ),
              const SizedBox(width: 14),
              AurTextAction(
                label: 'Save to notes',
                icon: Icons.bookmark_add_outlined,
                onTap: onSave,
              ),
              const Spacer(),
              Text(
                'Playback is simulated',
                style: AurType.sansStyle(
                  context,
                  size: 8.5,
                  color: aur.inkFaint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
