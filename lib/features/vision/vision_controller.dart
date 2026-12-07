import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/aurel_api_client.dart';
import '../../core/tts_service.dart';
import 'vision_models.dart';

/// Blind-first AUREL Eyes controller.
///
/// Interaction is deliberately push-to-talk: hold anywhere on the screen to
/// open one speech session, speak, and release to submit. There is no wake
/// word, no always-on recognizer loop and no microphone follow-up.
class VisionController extends ChangeNotifier {
  VisionController({
    Future<AurelApiClient> Function()? apiProvider,
    void Function(AurelUsage usage)? onUsage,
    this.defaultLanguage = 'en-IN',
    void Function(String language)? onLanguageChanged,
  })  : _apiProvider = apiProvider,
        _onUsage = onUsage,
        _onLanguageChanged = onLanguageChanged;

  static const _methods = MethodChannel('ai.aurel.vision/methods');
  static const _events = EventChannel('ai.aurel.vision/events');

  final Future<AurelApiClient> Function()? _apiProvider;
  final void Function(AurelUsage usage)? _onUsage;
  final void Function(String language)? _onLanguageChanged;
  final String defaultLanguage;
  final TtsService _tts = TtsService();
  final LinkedHashMap<String, TtsReply> _ttsCache = LinkedHashMap();

  VisionScene? scene;
  VisionOcrResult? lastOcr;
  VisionSettings settings = const VisionSettings();
  String status = 'idle';
  String? statusMessage;
  String? error;
  String? voiceError;
  String? liveTranscript;
  bool micBlocked = false;
  bool listening = false;
  bool speaking = false;
  bool busy = false;
  bool started = false;
  bool cameraReady = false;
  bool detectorReady = false;
  String? lastSpoken;
  final List<VisionLogEntry> log = [];

  bool _disposed = false;
  bool _settingsLoaded = false;
  bool _processing = false;
  bool _remoteSpeech = false;
  bool _finishRequested = false;
  int _speechGeneration = 0;
  int _listenEpoch = 0;
  int _lastSceneUiAt = 0;
  Completer<String?>? _pendingTranscript;
  StreamSubscription<dynamic>? _eventsSub;
  Timer? _pollTimer;
  Timer? _speechWatchdog;
  Timer? _finishWatchdog;

  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get processing => _processing;
  bool get torchOn => scene?.torch == true;
  String get lightLevel => scene?.light ?? 'unknown';
  bool get hindi => settings.hindi;

  void initialize() {
    _loadSettings();
    if (!isAndroid) {
      error = 'AUREL Eyes is available on Android.';
      _safeNotify();
      return;
    }
    _eventsSub ??= _events.receiveBroadcastStream().listen(
          _onEvent,
          onError: (Object event) {
            error = 'Vision channel error: $event';
            _safeNotify();
          },
        );
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      settings = VisionSettings(
        speechEnabled: prefs.getBool('aurel.vision.speech') ?? true,
        language: prefs.getString('aurel.vision.language') ?? defaultLanguage,
      );
      _settingsLoaded = true;
      if (!_disposed) _safeNotify();
    } catch (_) {}
  }

  Future<void> _persistSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('aurel.vision.speech', settings.speechEnabled);
      await prefs.setString('aurel.vision.language', settings.language);
    } catch (_) {}
  }

  Future<bool> ensureCameraPermission() async {
    if (!isAndroid) return false;
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      if (!status.isGranted) {
        error = status.isPermanentlyDenied
            ? 'Camera is blocked. Open Android Settings → Apps → AUREL → Permissions → Camera.'
            : 'Camera permission is required for AUREL Eyes.';
        _safeNotify();
        return false;
      }
      return true;
    } catch (e) {
      error = 'Could not request camera permission: $e';
      _safeNotify();
      return false;
    }
  }

  Future<bool> _ensureMicrophonePermission() async {
    if (!isAndroid) return false;
    try {
      var status = await Permission.microphone.status;
      if (!status.isGranted) {
        status = await Permission.microphone.request();
      }
      if (!status.isGranted) {
        micBlocked = true;
        voiceError = 'Microphone permission is required for hold-to-talk. '
            'Allow it in Android Settings.';
        return false;
      }
      micBlocked = false;
      return true;
    } catch (e) {
      micBlocked = true;
      voiceError = 'Could not request microphone permission: $e';
      return false;
    }
  }

  Future<void> start() async {
    initialize();
    if (!_settingsLoaded) await _loadSettings();
    if (!isAndroid) return;
    if (!await ensureCameraPermission()) return;
    final micReady = await _ensureMicrophonePermission();
    try {
      await _methods.invokeMethod<bool>('start');
      started = true;
      error = null;
      voiceError = micReady ? null : voiceError;
      await _methods.invokeMethod('setLanguage', {'language': settings.language});
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => _poll());
      _safeNotify();
    } on MissingPluginException {
      error = 'The AUREL Eyes native engine is not installed in this build.';
      _safeNotify();
    } catch (e) {
      error = 'Could not start AUREL Eyes: $e';
      _safeNotify();
    }
  }

  Future<void> stop() async {
    _cancelListening();
    _pollTimer?.cancel();
    _pollTimer = null;
    _speechWatchdog?.cancel();
    _speechWatchdog = null;
    _speechGeneration++;
    await _tts.stop();
    try {
      await _methods.invokeMethod('stop');
    } catch (_) {}
    started = false;
    listening = false;
    speaking = false;
    cameraReady = false;
    detectorReady = false;
    _safeNotify();
  }

  Future<void> pauseForBackground() async {
    _cancelListening();
    await stopSpeaking();
  }

  Future<void> resumeFromBackground() async {
    // Nothing to resume: listening starts only while the user holds.
  }

  Future<void> _poll() async {
    if (!isAndroid || !started) return;
    try {
      final raw = await _methods.invokeMapMethod<String, dynamic>('getScene');
      if (raw == null || _disposed) return;
      if (raw['objects'] is List) {
        _applyScene(VisionScene.fromJson(raw));
      } else {
        _applyStatus(raw);
        if (!_disposed) _safeNotify();
      }
    } catch (_) {
      // EventChannel remains the primary path; the poll is a watchdog.
    }
  }

  void _applyScene(VisionScene next) {
    if (scene?.timestampMs == next.timestampMs) return;
    scene = next;
    cameraReady = next.cameraReady;
    detectorReady = next.detectorReady;
    status = 'running';
    statusMessage = null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSceneUiAt < 180) return;
    _lastSceneUiAt = now;
    _safeNotify();
  }

  void _applyStatus(Map<String, dynamic> event) {
    status = event['status'] as String? ?? status;
    statusMessage = event['message'] as String?;
    cameraReady = event['camera_ready'] as bool? ?? cameraReady;
    detectorReady = event['detector_ready'] as bool? ?? detectorReady;
    if (event['message'] is String && event['status'] == 'error') {
      error = event['message'] as String;
    }
    if (event['status'] == 'running') {
      error = null;
    }
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final event = Map<String, dynamic>.from(raw);
    final type = event['type'] as String? ?? '';
    switch (type) {
      case 'scene':
        _applyScene(VisionScene.fromJson(event));
        return;
      case 'status':
        _applyStatus(event);
        break;
      case 'ocr':
        lastOcr = VisionOcrResult.fromJson(event);
        break;
      case 'listening':
        final active = event['active'] as bool? ?? false;
        if (active) {
          listening = true;
        } else if (_pendingTranscript == null) {
          listening = false;
        }
        break;
      case 'transcript':
        final text = (event['text'] as String? ?? '').trim();
        final isFinal = event['final'] == true;
        if (text.isEmpty) break;
        liveTranscript = text;
        if (!isFinal) break;
        final pending = _pendingTranscript;
        if (pending != null) {
          _finishWatchdog?.cancel();
          _finishWatchdog = null;
          _pendingTranscript = null;
          listening = false;
          if (!pending.isCompleted) pending.complete(text);
        }
        break;
      case 'speech_error':
        final message = event['message'] as String? ??
            'Speech recognition failed.';
        final code = (event['code'] as num?)?.toInt() ?? 0;
        debugPrint('[aurel.eyes] stt error code=$code message=$message');
        _finishWatchdog?.cancel();
        _finishWatchdog = null;
        final pending = _pendingTranscript;
        _pendingTranscript = null;
        listening = false;
        if (code != 7 && code != 6) {
          voiceError = message;
        }
        if (pending != null && !pending.isCompleted) pending.complete(null);
        break;
      case 'tts_done':
      case 'tts_error':
        if (!_remoteSpeech) _onSpeechFinished();
        break;
      default:
        break;
    }
    if (!_disposed) _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // Hold-to-talk
  // ---------------------------------------------------------------------------

  /// Called when the user presses and holds anywhere on the Eyes screen.
  Future<void> startListening() async {
    if (!isAndroid || !started || busy || _disposed) return;
    if (_pendingTranscript != null) return;

    final epoch = ++_listenEpoch;
    _finishRequested = false;
    _finishWatchdog?.cancel();
    _finishWatchdog = null;
    if (speaking) await stopSpeaking();
    final micReady = await _ensureMicrophonePermission();
    if (!micReady || _disposed || epoch != _listenEpoch) {
      _safeNotify();
      return;
    }
    if (_finishRequested) {
      // The finger was released while permissions were being checked.
      _finishRequested = false;
      return;
    }

    final completer = Completer<String?>();
    _pendingTranscript = completer;
    listening = true;
    liveTranscript = null;
    voiceError = null;
    _safeNotify();
    try {
      await _methods.invokeMethod('startListening');
    } catch (error) {
      _pendingTranscript = null;
      listening = false;
      voiceError = error is PlatformException
          ? (error.message ?? 'Speech recognition is unavailable.')
          : 'Speech recognition is unavailable.';
      _safeNotify();
      return;
    }
    if (_finishRequested) unawaited(_finishNativeListening());

    String? text;
    try {
      text = await completer.future.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      text = null;
      unawaited(_methods.invokeMethod('stopListening').catchError((_) => null));
    }
    if (_disposed || epoch != _listenEpoch) return;
    _pendingTranscript = null;
    listening = false;
    _finishRequested = false;
    if (text == null || text.trim().isEmpty) {
      voiceError = 'I didn’t catch that. Hold and try again.';
      _safeNotify();
      return;
    }
    await ask(text, fromVoice: true);
  }

  /// Called when the user releases the hold. Finalizes recognition and lets
  /// the result flow into [ask].
  Future<void> finishListening() async {
    _finishRequested = true;
    if (!listening) return;
    await _finishNativeListening();
    _finishWatchdog?.cancel();
    _finishWatchdog = Timer(const Duration(seconds: 6), () {
      if (_disposed || _pendingTranscript == null) return;
      debugPrint('[aurel.eyes] stt finalize timeout');
      voiceError = 'I didn’t catch that. Hold and try again.';
      _cancelListening();
      _safeNotify();
    });
  }

  Future<void> _finishNativeListening() async {
    try {
      await _methods.invokeMethod('finishListening');
    } catch (_) {}
  }

  void _cancelListening() {
    _listenEpoch++;
    _finishRequested = false;
    _finishWatchdog?.cancel();
    _finishWatchdog = null;
    final pending = _pendingTranscript;
    _pendingTranscript = null;
    listening = false;
    if (pending != null && !pending.isCompleted) pending.complete(null);
    unawaited(_methods.invokeMethod('stopListening').catchError((_) => null));
  }

  Future<void> cancelListening() async {
    _cancelListening();
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // Sarvam speech
  // ---------------------------------------------------------------------------

  Duration _watchdogFor(String text) {
    final millis = 9000 + text.length * 90;
    return Duration(milliseconds: millis.clamp(12000, 35000).toInt());
  }

  Future<void> _speak(String text) async {
    final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty || _disposed) return;
    lastSpoken = clean;
    addLog(fromUser: false, text: clean);
    if (!settings.speechEnabled) return;

    _cancelListening();
    final generation = ++_speechGeneration;
    _remoteSpeech = false;
    speaking = true;
    _safeNotify();
    _speechWatchdog?.cancel();
    _speechWatchdog = Timer(_watchdogFor(clean), () {
      if (_disposed || generation != _speechGeneration) return;
      _speechGeneration++;
      unawaited(_tts.stop());
      unawaited(_methods.invokeMethod('stopSpeaking').catchError((_) => null));
      _onSpeechFinished();
    });
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _methods.invokeMethod('stopSpeaking');
    } catch (_) {}

    final language = settings.language;
    final cacheKey = '$language|$clean';
    TtsReply? reply = _ttsCache[cacheKey];
    try {
      if (reply == null) {
        final api = await _apiProvider?.call();
        if (api == null) throw StateError('Speech backend is unavailable.');
        reply = await api
            .visionTts(text: clean, language: language)
            .timeout(const Duration(seconds: 6));
        if (reply.usage != null) _onUsage?.call(reply.usage!);
        _ttsCache[cacheKey] = reply;
        while (_ttsCache.length > 24) {
          _ttsCache.remove(_ttsCache.keys.first);
        }
      }
      if (_disposed || generation != _speechGeneration) return;
      _remoteSpeech = true;
      await _tts.playBytesToCompletion(reply.audio, reply.mimeType);
      if (_disposed || generation != _speechGeneration) return;
      _onSpeechFinished();
    } catch (_) {
      if (_disposed || generation != _speechGeneration) return;
      _remoteSpeech = false;
      try {
        await _methods.invokeMethod('speak', {'text': clean, 'flush': true});
      } catch (_) {
        _onSpeechFinished();
      }
    }
  }

  void _onSpeechFinished() {
    _speechWatchdog?.cancel();
    _speechWatchdog = null;
    if (!speaking) return;
    speaking = false;
    _remoteSpeech = false;
    _safeNotify();
  }

  Future<void> stopSpeaking() async {
    _speechGeneration++;
    _speechWatchdog?.cancel();
    _speechWatchdog = null;
    _remoteSpeech = false;
    final wasSpeaking = speaking;
    speaking = false;
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _methods.invokeMethod('stopSpeaking');
    } catch (_) {}
    if (wasSpeaking) _safeNotify();
  }

  Future<void> announceReady() async {
    await _speak(
      hindi
          ? 'ऑरेल तैयार है। स्क्रीन पर कहीं भी दबाकर रखिए और पूछिए सामने क्या है।'
          : 'AUREL ready. Hold anywhere on the screen and ask what is in front of you.',
    );
  }

  Future<void> announceSafety() async {
    await _speak(
      hindi
          ? 'ऑरेल आइज़ एक सहायक है, आपकी छड़ी या गाइड डॉग का विकल्प नहीं। दूरी अनुमानित होती है और मैं रास्ता सुरक्षित होने की गारंटी नहीं दे सकता।'
          : 'AUREL Eyes is an assistant, not a replacement for your cane or guide dog. '
              'Distances are estimates and I cannot guarantee that a path is safe.',
    );
  }

  Future<void> repeatLast() async {
    final text = lastSpoken;
    if (text == null || text.isEmpty) {
      await _speak(hindi ? 'अभी कुछ नहीं कहा।' : 'Nothing to repeat yet.');
      return;
    }
    await _speak(text);
  }

  // ---------------------------------------------------------------------------
  // Blind-mode answers
  // ---------------------------------------------------------------------------

  Future<void> scan({bool detailed = false}) async {
    if (busy || !started || _disposed) return;
    await _poll();
    if (_disposed) return;
    final current = scene;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (current == null ||
        now - current.timestampMs > 8000 ||
        !current.cameraReady) {
      await _speak(hindi ? 'कैमरा शुरू हो रहा है।' : 'Camera is starting.');
      return;
    }
    await _speak(sceneSummary(current, detailed: detailed, hindi: hindi));
  }

  Future<void> ask(String input, {bool fromVoice = false}) async {
    final text = input.trim();
    if (text.isEmpty) return;
    _processing = true;
    addLog(fromUser: true, text: text);
    final normalized = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s\u0900-\u097F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    try {
      if (normalized == 'stop' ||
          normalized == 'quiet' ||
          normalized == 'be quiet' ||
          normalized == 'cancel' ||
          normalized == 'रुको' ||
          normalized == 'चुप') {
        await stopSpeaking();
        return;
      }
      if (normalized == 'repeat' ||
          normalized == 'say that again' ||
          normalized == 'दोहराओ') {
        await repeatLast();
        return;
      }
      if (normalized.contains('read') ||
          normalized.contains('what does it say') ||
          normalized.contains('what is written') ||
          normalized.contains('पढ़ो') ||
          normalized.contains('पढ़िए')) {
        await readText();
        return;
      }
      if (normalized == 'hindi' ||
          normalized.contains('speak hindi') ||
          normalized.contains('हिंदी में')) {
        await _setLanguage('hi-IN', announce: true);
        return;
      }
      if (normalized == 'english' ||
          normalized.contains('speak english') ||
          normalized.contains('अंग्रेज़ी में')) {
        await _setLanguage('en-IN', announce: true);
        return;
      }
      if (normalized.contains('how many people') ||
          normalized.contains('count people') ||
          normalized.contains('कितने लोग')) {
        final count = scene?.objects.where((o) => o.label == 'person').length ?? 0;
        await _speak(
          count == 0
              ? (hindi ? 'कोई व्यक्ति नहीं दिख रहा।' : 'No person in view.')
              : (hindi
                  ? '$count ${count == 1 ? 'व्यक्ति' : 'लोग'} दिख रहे हैं।'
                  : '$count ${count == 1 ? 'person' : 'people'} in view.'),
        );
        return;
      }
      if (normalized.contains('is it clear') ||
          normalized.contains('can i walk') ||
          normalized.contains('safe to walk') ||
          normalized.contains('anything in my way') ||
          normalized.contains('obstacle') ||
          normalized.contains('रास्ता साफ')) {
        await _safetyAnswer();
        return;
      }
      if (normalized.contains('describe more') ||
          normalized.contains('more detail') ||
          normalized.contains('more details') ||
          normalized.contains('और बताओ')) {
        await scan(detailed: true);
        return;
      }
      if (normalized.contains('what do you see') ||
          normalized.contains('what can you see') ||
          normalized.contains('what is in front') ||
          normalized.contains('what s in front') ||
          normalized.contains('whats in front') ||
          normalized.contains('look around') ||
          normalized.contains('scan') ||
          normalized.contains('describe') ||
          normalized.contains('what is this') ||
          normalized.contains('what s this') ||
          normalized.contains('सामने क्या') ||
          normalized.contains('क्या दिख')) {
        await scan(detailed: normalized.contains('describe'));
        return;
      }
      if (normalized.contains('where') ||
          normalized.contains('how far') ||
          normalized.contains('find') ||
          normalized.contains('is there') ||
          normalized.contains('do you see') ||
          normalized.contains('can you see') ||
          normalized.contains('कहाँ') ||
          normalized.contains('कितनी दूर')) {
        await _objectQuery(normalized);
        return;
      }

      await _speak(
        hindi
            ? 'स्क्रीन पर दबाकर रखिए और पूछिए सामने क्या है।'
            : 'Hold the screen and ask what is in front of you.',
      );
    } finally {
      _processing = false;
      if (!_disposed) _safeNotify();
    }
  }

  Future<void> _objectQuery(String normalized) async {
    var query = normalized
        .replaceFirst(RegExp(r'^(please\s+)?'), '')
        .replaceFirst(RegExp(r'^(can you|could you|do you)\s+'), '')
        .replaceFirst(
          RegExp(r'^(find|where is|where are|how far is|how far are|is there|do you see|can you see)\s+'),
          '',
        )
        .replaceFirst(RegExp(r'^(the|a|an|my|our)\s+'), '')
        .replaceFirst(RegExp(r'\s+(in front of me|ahead|around|here|please)$'), '')
        .trim();
    if (query == 'it' || query == 'that' || query == 'this') {
      query = scene?.objects.isNotEmpty == true
          ? scene!.objects.first.label
          : query;
    }
    if (query.isEmpty) {
      await scan();
      return;
    }
    const unsupported = {
      'door': 'doors',
      'doors': 'doors',
      'stairs': 'stairs',
      'staircase': 'stairs',
      'steps': 'steps',
      'curb': 'curbs',
      'kerb': 'curbs',
      'pothole': 'potholes',
      'pole': 'poles',
      'keys': 'keys',
      'key': 'keys',
    };
    if (unsupported.containsKey(query)) {
      await _speak(
        hindi
            ? 'मैं ${unsupported[query]} भरोसे से नहीं पहचान सकता।'
            : 'I cannot reliably recognise ${unsupported[query]} with this camera model.',
      );
      return;
    }
    final object = scene?.bestFor(query);
    if (object == null) {
      await _speak(
        hindi
            ? '$query नहीं दिख रहा। फ़ोन धीरे-धीरे घुमाइए।'
            : 'I don\'t see $query. Move the phone slowly.',
      );
      return;
    }
    await _speak(findAnswer(scene, query, hindi: hindi));
  }

  Future<void> _safetyAnswer() async {
    final objects = scene?.objects ?? const <VisionObject>[];
    final nearest = objects
        .where((o) => o.zone == 'center' || o.zone == 'left' || o.zone == 'right')
        .where((o) => o.distanceM < 3.0)
        .toList()
      ..sort((a, b) => a.distanceM.compareTo(b.distanceM));
    if (nearest.isEmpty) {
      await _speak(
        hindi
            ? 'दो मीटर के भीतर कोई पहचानी वस्तु नहीं दिख रही। मैं रास्ता सुरक्षित होने की गारंटी नहीं दे सकता।'
            : 'No recognised object within two metres. I can\'t guarantee the path is clear.',
      );
      return;
    }
    final o = nearest.first;
    await _speak(
      hindi
          ? '${o.hindiLabel}, ${o.distanceWords(hindi: true)} ${o.positionPhrase(hindi: true)}। मैं रास्ता सुरक्षित होने की गारंटी नहीं दे सकता।'
          : '${o.displayLabel}, ${o.distanceWords()} ${o.positionPhrase()}. I can\'t guarantee the path is clear.',
    );
  }

  Future<void> readText() async {
    if (busy || !isAndroid || _disposed) return;
    busy = true;
    _safeNotify();
    try {
      final raw = await _methods.invokeMapMethod<String, dynamic>('readText');
      if (raw == null) {
        await _speak(hindi ? 'कुछ पढ़ने को नहीं मिला।' : 'No readable text.');
        return;
      }
      final result = VisionOcrResult.fromJson(raw);
      lastOcr = result;
      if (result.isEmpty) {
        await _speak(
          hindi
              ? 'कुछ पढ़ने को नहीं मिला। फ़ोन पास लाइए।'
              : 'No readable text. Move the phone closer.',
        );
        return;
      }
      final text = result.text.trim();
      final spoken = text.length > 1200
          ? '${text.substring(0, 1200)}. There is more text on screen.'
          : text;
      await _speak(spoken);
    } catch (_) {
      await _speak(
        hindi ? 'पढ़ नहीं पाया। फ़ोन पास लाइए।' : 'Could not read that. Move the phone closer.',
      );
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  Future<void> _setLanguage(String language, {bool announce = false}) async {
    settings = settings.copyWith(language: language);
    await _persistSettings();
    _onLanguageChanged?.call(language);
    _safeNotify();
    try {
      await _methods.invokeMethod('setLanguage', {'language': language});
    } catch (_) {}
    if (announce) {
      await _speak(
        language.startsWith('hi') ? 'अब हिंदी में सुनूंगा।' : 'Speaking English now.',
      );
    }
  }

  Future<void> setSpeechEnabled(bool enabled) async {
    settings = settings.copyWith(speechEnabled: enabled);
    await _persistSettings();
    _safeNotify();
    if (!enabled) await stopSpeaking();
  }

  Future<void> setLanguage(String language) async {
    await _setLanguage(language, announce: true);
  }

  void addLog({required bool fromUser, required String text}) {
    log.add(VisionLogEntry(fromUser: fromUser, text: text, at: DateTime.now()));
    while (log.length > 24) {
      log.removeAt(0);
    }
    if (!_disposed) _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _listenEpoch++;
    final pending = _pendingTranscript;
    _pendingTranscript = null;
    if (pending != null && !pending.isCompleted) pending.complete(null);
    _pollTimer?.cancel();
    _speechWatchdog?.cancel();
    _finishWatchdog?.cancel();
    _eventsSub?.cancel();
    _speechGeneration++;
    unawaited(
      _tts.stop().then((_) => _tts.dispose()).catchError((_) {}),
    );
    unawaited(_methods.invokeMethod('stopListening').catchError((_) => null));
    unawaited(_methods.invokeMethod('stopSpeaking').catchError((_) => null));
    unawaited(_methods.invokeMethod('stop').catchError((_) => null));
    super.dispose();
  }
}
