import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_endpoint.dart';
import 'aurel_api_client.dart';
import 'aurel_device_service.dart';
import 'models.dart';

class AppController extends ChangeNotifier {
  AppController(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  final AurelDeviceService _deviceService = AurelDeviceService();
  StreamSubscription<BluetoothDevice>? _deviceSubscription;
  bool _deviceWatcherStarted = false;

  static const _configuredApiBaseUrl = String.fromEnvironment(
    'AUREL_API_URL',
    defaultValue: '',
  );

  /// Production builds must be compiled with
  /// `--dart-define=AUREL_API_URL=https://api.yourdomain.com`.
  /// Debug builds fall back to the USB/adb-reverse development backend.
  static String get defaultApiBaseUrl {
    if (_configuredApiBaseUrl.trim().isNotEmpty) {
      return ApiEndpoint.normalize(_configuredApiBaseUrl);
    }
    if (kReleaseMode) return '';
    return 'http://127.0.0.1:8000';
  }

  bool get apiConfigured => apiBaseUrl.isNotEmpty;

  bool onboardingComplete = false;
  bool isGuest = true;
  String accountName = 'Vishruth';
  String accountEmail = '';
  String deviceId = '';
  String apiBaseUrl = defaultApiBaseUrl;
  String? accessToken;
  String? refreshToken;
  DateTime? accessTokenExpiresAt;
  String authUserId = '';
  AurelSettings settings = const AurelSettings();
  Usage usage = _seedUsage();
  BluetoothDevice device = const BluetoothDevice.unknown();

  List<MemoryItem> memories = [];
  List<Conversation> conversations = [];
  List<VoiceNote> notes = [];
  List<Reminder> reminders = [];

  bool get isPlus => usage.plan == Plan.plus;
  bool get hasDevice => device.isExternal;
  bool get isNativeAndroid => _deviceService.isNativeAndroid;
  bool get isPreviewPlatform => _deviceService.isPreviewPlatform;
  AurelDeviceService get deviceService => _deviceService;

  bool get isSignedIn =>
      !isGuest && accessToken != null && accessToken!.isNotEmpty;

  AurelApiClient get api => AurelApiClient(
        baseUrl: apiBaseUrl,
        deviceId: deviceId,
        accessToken: accessToken,
      );

  /// Returns a client with a still-valid Supabase access token when possible.
  Future<AurelApiClient> apiForRequest() async {
    if (!apiConfigured) {
      throw AurelApiException(
        'No AUREL backend is configured. Build the app with '
        '--dart-define=AUREL_API_URL=https://api.yourdomain.com.',
      );
    }
    await refreshAuthIfNeeded();
    return api;
  }

  /// Transient guard: only one voice session may be mounted at a time.
  bool voiceSessionActive = false;

  bool beginVoiceSession() {
    if (voiceSessionActive) return false;
    voiceSessionActive = true;
    return true;
  }

  void endVoiceSession() {
    voiceSessionActive = false;
  }

  static Usage _seedUsage() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);
    return Usage(
      voiceSecondsUsed: 702,
      textMessagesUsed: 14,
      plan: Plan.free,
      periodStart: start,
      periodEnd: end,
    );
  }

  void _load() {
    onboardingComplete = _prefs.getBool('aurel.onboardingComplete') ?? false;
    isGuest = _prefs.getBool('aurel.isGuest') ?? true;
    accountName = _prefs.getString('aurel.accountName') ?? 'Vishruth';
    accountEmail = _prefs.getString('aurel.accountEmail') ?? '';
    deviceId = _prefs.getString('aurel.deviceId') ?? newId('dev');
    accessToken = _prefs.getString('aurel.accessToken');
    refreshToken = _prefs.getString('aurel.refreshToken');
    authUserId = _prefs.getString('aurel.authUserId') ?? '';
    accessTokenExpiresAt =
        DateTime.tryParse(_prefs.getString('aurel.accessTokenExpiresAt') ?? '');
    if (accessToken != null && accessToken!.isNotEmpty) {
      isGuest = false;
    }
    final storedApi = _prefs.getString('aurel.apiBaseUrl')?.trim() ?? '';
    final candidate = storedApi.isNotEmpty ? storedApi : defaultApiBaseUrl;
    // A development URL saved over USB must never follow the user into a
    // production release. Invalid/cleartext values fall back to the build-time
    // HTTPS URL until the user explicitly configures a valid one.
    apiBaseUrl = ApiEndpoint.validate(candidate, requireHttps: kReleaseMode) == null
        ? ApiEndpoint.normalize(candidate)
        : defaultApiBaseUrl;

    if (_prefs.getString('aurel.settings') case final raw?) {
      try {
        settings = AurelSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        settings = const AurelSettings();
      }
    }

    if (_prefs.getString('aurel.usage') case final raw?) {
      try {
        usage = Usage.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        usage = _seedUsage();
      }
    }

    if (_deviceService.isNativeAndroid) {
      // Never show a remembered route as if it were live. Refresh from Android
      // once the app shell starts.
      device = const BluetoothDevice.unknown();
    } else if (_prefs.getString('aurel.device') case final raw?) {
      try {
        device = BluetoothDevice.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        device = _deviceService.previewDevice;
      }
    } else {
      device = _deviceService.previewDevice;
    }

    memories = _readList('aurel.memories', MemoryItem.fromJson) ?? _demoMemories();
    conversations = _readList('aurel.conversations', Conversation.fromJson) ?? _demoConversations();
    notes = _readList('aurel.notes', VoiceNote.fromJson) ?? _demoNotes();
    reminders = _readList('aurel.reminders', Reminder.fromJson) ?? _demoReminders();
    _persist();
  }

  List<T>? _readList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return null;
    }
  }

  void _persist() {
    unawaited(_prefs.setBool('aurel.onboardingComplete', onboardingComplete));
    unawaited(_prefs.setBool('aurel.isGuest', isGuest));
    unawaited(_prefs.setString('aurel.accountName', accountName));
    unawaited(_prefs.setString('aurel.accountEmail', accountEmail));
    unawaited(_prefs.setString('aurel.deviceId', deviceId));
    unawaited(_prefs.setString('aurel.apiBaseUrl', apiBaseUrl));
    unawaited(_prefs.setString('aurel.accessToken', accessToken ?? ''));
    unawaited(_prefs.setString('aurel.refreshToken', refreshToken ?? ''));
    unawaited(_prefs.setString('aurel.authUserId', authUserId));
    unawaited(_prefs.setString(
      'aurel.accessTokenExpiresAt',
      accessTokenExpiresAt?.toIso8601String() ?? '',
    ));
    unawaited(_prefs.setString('aurel.settings', jsonEncode(settings.toJson())));
    unawaited(_prefs.setString('aurel.usage', jsonEncode(usage.toJson())));
    if (!_deviceService.isNativeAndroid) {
      unawaited(_prefs.setString('aurel.device', jsonEncode(device.toJson())));
    }
    unawaited(_prefs.setString('aurel.memories', jsonEncode(memories.map((m) => m.toJson()).toList())));
    unawaited(_prefs.setString('aurel.conversations', jsonEncode(conversations.map((c) => c.toJson()).toList())));
    unawaited(_prefs.setString('aurel.notes', jsonEncode(notes.map((n) => n.toJson()).toList())));
    unawaited(_prefs.setString('aurel.reminders', jsonEncode(reminders.map((r) => r.toJson()).toList())));
  }

  // ---------------------------------------------------------------------------
  // Onboarding and profile
  // ---------------------------------------------------------------------------

  void completeOnboarding({required bool guest, String? email, String? name}) {
    // A real Supabase session always wins over the guest flag.
    isGuest = guest && (accessToken == null || accessToken!.isEmpty);
    accountEmail = email?.trim() ?? accountEmail;
    if (name != null && name.trim().isNotEmpty) {
      accountName = name.trim();
    } else if (accountEmail.isNotEmpty) {
      final prefix = accountEmail.split('@').first.replaceAll(RegExp(r'[^a-zA-Z]'), '');
      if (prefix.isNotEmpty) {
        accountName = '${prefix[0].toUpperCase()}${prefix.substring(1)}';
      }
    }
    onboardingComplete = true;
    _persist();
    notifyListeners();
  }

  void updateProfileName(String name) {
    if (name.trim().isEmpty) return;
    accountName = name.trim();
    _persist();
    notifyListeners();
  }

  void replayOnboarding() {
    onboardingComplete = false;
    _persist();
    notifyListeners();
  }

  /// Returns a user-facing validation error, or null when the URL was saved.
  String? updateApiBaseUrl(String value) {
    final error = ApiEndpoint.validate(value, requireHttps: kReleaseMode);
    if (error != null) return error;
    apiBaseUrl = ApiEndpoint.normalize(value);
    _persist();
    notifyListeners();
    return null;
  }

  Future<AuthSession> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final session = await AurelApiClient(
      baseUrl: apiBaseUrl,
      deviceId: deviceId,
    ).signUp(email: email, password: password, displayName: displayName);
    if (session.accessToken.isNotEmpty) {
      _applyAuthSession(session, email: email);
    }
    return session;
  }

  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final session = await AurelApiClient(
      baseUrl: apiBaseUrl,
      deviceId: deviceId,
    ).signIn(email: email, password: password);
    _applyAuthSession(session, email: email);
    return session;
  }

  Future<void> signOut() async {
    final client = AurelApiClient(
      baseUrl: apiBaseUrl,
      deviceId: deviceId,
      accessToken: accessToken,
    );
    await client.logout();
    accessToken = null;
    refreshToken = null;
    accessTokenExpiresAt = null;
    authUserId = '';
    isGuest = true;
    accountEmail = '';
    _persist();
    notifyListeners();
  }

  Future<void> initializeAccount() async {
    if (refreshToken != null && refreshToken!.isNotEmpty) {
      await refreshAuthIfNeeded();
    }
    await syncUsage();
  }

  Future<void> refreshAuthIfNeeded() async {
    final token = refreshToken;
    if (token == null || token.isEmpty) return;
    final expiry = accessTokenExpiresAt;
    if (accessToken != null &&
        accessToken!.isNotEmpty &&
        expiry != null &&
        expiry.isAfter(DateTime.now().add(const Duration(seconds: 60)))) {
      return;
    }
    try {
      final session = await AurelApiClient(
        baseUrl: apiBaseUrl,
        deviceId: deviceId,
      ).refresh(token);
      if (session.accessToken.isNotEmpty) {
        _applyAuthSession(session);
      }
    } catch (_) {
      // Keep the tokens on transient failures. The next request will surface a
      // clear auth error and the user can sign in again.
    }
  }

  Future<void> syncUsage() async {
    if (accessToken == null && isGuest) {
      // Guest usage is still server-metered; this is safe to call.
    }
    try {
      final remote = await api.usage();
      applyAurelUsage(remote);
    } catch (_) {
      // Local counters remain a fallback while the backend is unreachable.
    }
  }

  void applyAurelUsage(AurelUsage remote) {
    usage = Usage(
      voiceSecondsUsed: remote.voiceSecondsUsed,
      textMessagesUsed: remote.textMessagesUsed,
      transcriptionSecondsUsed: remote.transcriptionSecondsUsed,
      transcriptionLimitSeconds: remote.transcriptionLimitSeconds,
      plan: remote.plan == 'plus' ? Plan.plus : Plan.free,
      periodStart: remote.periodStart,
      periodEnd: remote.periodEnd,
    );
    _persist();
    notifyListeners();
  }

  void _applyAuthSession(AuthSession session, {String? email}) {
    accessToken = session.accessToken;
    refreshToken = session.refreshToken.isNotEmpty ? session.refreshToken : refreshToken;
    accessTokenExpiresAt =
        DateTime.now().add(Duration(seconds: session.expiresIn));
    if (session.userId.isNotEmpty) authUserId = session.userId;
    if (session.email.isNotEmpty) accountEmail = session.email;
    if (email != null && email.trim().isNotEmpty) accountEmail = email.trim();
    if (session.displayName.trim().isNotEmpty &&
        (accountName.trim().isEmpty || accountName == 'Vishruth')) {
      accountName = session.displayName.trim();
    } else if (accountEmail.isNotEmpty &&
        (accountName.trim().isEmpty || accountName == 'Vishruth')) {
      final prefix = accountEmail.split('@').first.replaceAll(RegExp(r'[^a-zA-Z]'), '');
      if (prefix.isNotEmpty) {
        accountName = '${prefix[0].toUpperCase()}${prefix.substring(1)}';
      }
    }
    isGuest = false;
    _persist();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await signOut();
    await _prefs.clear();
    onboardingComplete = false;
    isGuest = true;
    accountName = 'Vishruth';
    accountEmail = '';
    accessToken = null;
    refreshToken = null;
    accessTokenExpiresAt = null;
    authUserId = '';
    settings = const AurelSettings();
    usage = _seedUsage();
    device = _deviceService.isNativeAndroid
        ? const BluetoothDevice.unknown()
        : _deviceService.previewDevice;
    memories = [];
    conversations = [];
    notes = [];
    reminders = [];
    notifyListeners();
  }

  void resetPersonalization() {
    settings = settings.copyWith(
      voiceId: 'aurel',
      language: 'en-IN',
      responseStyle: ResponseStyle.balanced,
      speakingSpeed: 1.0,
      proactive: false,
    );
    _persist();
    notifyListeners();
  }

  void updateSettings(AurelSettings next) {
    settings = next;
    _persist();
    notifyListeners();
  }

  void setMemoryEnabled(bool enabled) {
    updateSettings(settings.copyWith(memoryEnabled: enabled));
  }

  void toggleTheme() {
    updateSettings(settings.copyWith(darkMode: !settings.darkMode));
  }

  /// Starts the real Android route watcher and performs the first snapshot.
  /// Safe to call multiple times.
  Future<void> initializeDevice() async {
    if (_deviceService.isNativeAndroid) {
      if (!_deviceWatcherStarted) {
        _deviceWatcherStarted = true;
        _deviceSubscription = _deviceService.deviceChanges.listen((next) {
          device = next;
          notifyListeners();
        });
      }
      await refreshDevice();
      return;
    }
    if (device.source != 'preview' && device.route == AudioRoute.none) {
      device = _deviceService.previewDevice;
      notifyListeners();
    }
  }

  Future<void> refreshDevice() async {
    if (!_deviceService.isNativeAndroid) return;
    try {
      device = await _deviceService.snapshot();
    } on PlatformException {
      device = device.copyWith(bluetoothPermissionDenied: true);
    } catch (_) {
      device = device.copyWith(bluetoothPermissionDenied: true);
    }
    notifyListeners();
  }

  Future<bool> requestBluetoothPermission() async {
    final granted = await _deviceService.ensureBluetoothPermission();
    await refreshDevice();
    return granted;
  }

  /// Preview-only switch used on web/desktop; never exposed on Android.
  void setDeviceConnected(bool connected) {
    if (_deviceService.isNativeAndroid) return;
    device = connected
        ? _deviceService.previewDevice
        : const BluetoothDevice(
            connected: false,
            name: 'Phone speaker',
            route: AudioRoute.speaker,
            codec: 'Built-in',
            battery: null,
            micRouteVerified: false,
            inputName: 'Phone mic',
            inputRoute: 'Phone mic',
            source: 'preview',
          );
    notifyListeners();
  }

  @override
  void dispose() {
    _deviceSubscription?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Memory
  // ---------------------------------------------------------------------------

  MemoryItem? memoryById(String id) {
    for (final memory in memories) {
      if (memory.id == id) return memory;
    }
    return null;
  }

  MemoryItem addMemory({
    required String content,
    required MemoryCategory category,
    String source = 'Saved by you',
  }) {
    final now = DateTime.now();
    final item = MemoryItem(
      id: newId('mem'),
      content: content.trim(),
      category: category,
      source: source,
      createdAt: now,
      updatedAt: now,
    );
    memories.insert(0, item);
    _persist();
    notifyListeners();
    return item;
  }

  void updateMemory(String id, {required String content, required MemoryCategory category}) {
    final index = memories.indexWhere((m) => m.id == id);
    if (index == -1) return;
    memories[index] = memories[index].copyWith(
      content: content.trim(),
      category: category,
      updatedAt: DateTime.now(),
    );
    _persist();
    notifyListeners();
  }

  void deleteMemory(String id) {
    memories.removeWhere((m) => m.id == id);
    _persist();
    notifyListeners();
  }

  void clearMemories() {
    memories.clear();
    _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------------------

  Conversation? conversationById(String id) {
    for (final conversation in conversations) {
      if (conversation.id == id) return conversation;
    }
    return null;
  }

  Conversation createConversation({String title = 'New conversation', List<Message> messages = const []}) {
    final now = DateTime.now();
    final conversation = Conversation(
      id: newId('conv'),
      title: title,
      messages: messages,
      createdAt: now,
      updatedAt: now,
    );
    conversations.insert(0, conversation);
    _persist();
    notifyListeners();
    return conversation;
  }

  void appendMessage(String conversationId, Message message) {
    final index = conversations.indexWhere((c) => c.id == conversationId);
    if (index == -1) return;
    final current = conversations[index];
    final messages = [...current.messages, message];
    var title = current.title;
    if (message.role == MessageRole.user &&
        (title == 'New conversation' || title.trim().isEmpty)) {
      title = titleFromPrompt(message.content);
    }
    conversations[index] = current.copyWith(
      title: title,
      messages: messages,
      updatedAt: DateTime.now(),
    );
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _persist();
    notifyListeners();
  }

  void updateMessage(String conversationId, String messageId, String content) {
    final index = conversations.indexWhere((c) => c.id == conversationId);
    if (index == -1) return;
    final current = conversations[index];
    final messages = current.messages
        .map((m) => m.id == messageId
            ? Message(id: m.id, role: m.role, content: content, createdAt: m.createdAt)
            : m)
        .toList();
    conversations[index] = current.copyWith(messages: messages, updatedAt: DateTime.now());
    _persist();
    notifyListeners();
  }

  void renameConversation(String id, String title) {
    final index = conversations.indexWhere((c) => c.id == id);
    if (index == -1 || title.trim().isEmpty) return;
    conversations[index] = conversations[index].copyWith(title: title.trim());
    _persist();
    notifyListeners();
  }

  void deleteConversation(String id) {
    conversations.removeWhere((c) => c.id == id);
    _persist();
    notifyListeners();
  }

  void clearConversations() {
    conversations.clear();
    _persist();
    notifyListeners();
  }

  String titleFromPrompt(String prompt) {
    final cleaned = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return 'New conversation';
    final words = cleaned.split(' ');
    final title = words.take(6).join(' ');
    if (title.length > 44) return '${title.substring(0, 41)}…';
    return title;
  }

  // ---------------------------------------------------------------------------
  // Notes
  // ---------------------------------------------------------------------------

  VoiceNote? noteById(String id) {
    for (final note in notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  VoiceNote addNote({
    required String title,
    required String transcript,
    required Duration duration,
  }) {
    final note = VoiceNote(
      id: newId('note'),
      title: title.trim().isEmpty ? 'Untitled note' : title.trim(),
      transcript: transcript.trim(),
      duration: duration,
      createdAt: DateTime.now(),
    );
    notes.insert(0, note);
    _persist();
    notifyListeners();
    return note;
  }

  void updateNote(String id, {required String title, required String transcript}) {
    final index = notes.indexWhere((n) => n.id == id);
    if (index == -1) return;
    notes[index] = notes[index].copyWith(title: title.trim(), transcript: transcript.trim());
    _persist();
    notifyListeners();
  }

  void deleteNote(String id) {
    notes.removeWhere((n) => n.id == id);
    _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Reminders
  // ---------------------------------------------------------------------------

  void addReminder(String title, DateTime? dueAt) {
    if (title.trim().isEmpty) return;
    reminders.insert(0, Reminder(id: newId('rem'), title: title.trim(), dueAt: dueAt));
    _persist();
    notifyListeners();
  }

  void toggleReminder(String id) {
    final index = reminders.indexWhere((r) => r.id == id);
    if (index == -1) return;
    reminders[index] = reminders[index].copyWith(done: !reminders[index].done);
    _persist();
    notifyListeners();
  }

  void deleteReminder(String id) {
    reminders.removeWhere((r) => r.id == id);
    _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Usage and plan
  // ---------------------------------------------------------------------------

  void recordVoiceSession(Duration duration) {
    usage = usage.copyWith(voiceSecondsUsed: usage.voiceSecondsUsed + duration.inSeconds);
    _persist();
    notifyListeners();
  }

  void recordTextMessage() {
    usage = usage.copyWith(textMessagesUsed: usage.textMessagesUsed + 1);
    _persist();
    notifyListeners();
  }

  void activatePlus() {
    usage = usage.copyWith(plan: Plan.plus);
    _persist();
    notifyListeners();
  }

  void cancelPlus() {
    usage = usage.copyWith(plan: Plan.free);
    _persist();
    notifyListeners();
  }

  void resetUsageDemo() {
    usage = usage.copyWith(voiceSecondsUsed: 0, textMessagesUsed: 0);
    _persist();
    notifyListeners();
  }

  void resetDemoData() {
    memories = _demoMemories();
    conversations = _demoConversations();
    notes = _demoNotes();
    reminders = _demoReminders();
    usage = _seedUsage();
    settings = const AurelSettings();
    _persist();
    notifyListeners();
  }

  void clearAllUserContent() {
    memories.clear();
    conversations.clear();
    notes.clear();
    reminders.clear();
    _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Demo seed
  // ---------------------------------------------------------------------------

  List<MemoryItem> _demoMemories() {
    final now = DateTime.now();
    return [
      MemoryItem(
        id: newId('mem'),
        content: 'AUREL should feel like a quiet room you can talk in, not a chatbot with earbuds.',
        category: MemoryCategory.idea,
        source: 'Saved from a conversation',
        createdAt: now.subtract(const Duration(days: 2, hours: 3)),
        updatedAt: now.subtract(const Duration(days: 2, hours: 3)),
      ),
      MemoryItem(
        id: newId('mem'),
        content: 'Prefers the short answer first. Depth only when asked.',
        category: MemoryCategory.preference,
        source: 'Saved by you',
        createdAt: now.subtract(const Duration(days: 6)),
        updatedAt: now.subtract(const Duration(days: 6)),
      ),
      MemoryItem(
        id: newId('mem'),
        content: 'Building an audio-first prototype for everyday Bluetooth earbuds.',
        category: MemoryCategory.work,
        source: 'Saved from a conversation',
        createdAt: now.subtract(const Duration(days: 9)),
        updatedAt: now.subtract(const Duration(days: 9)),
      ),
      MemoryItem(
        id: newId('mem'),
        content: 'Morning check-ins should stay under two minutes and work with the screen off.',
        category: MemoryCategory.preference,
        source: 'Saved by you',
        createdAt: now.subtract(const Duration(days: 14)),
        updatedAt: now.subtract(const Duration(days: 14)),
      ),
      MemoryItem(
        id: newId('mem'),
        content: 'Idea: let the briefing start with one thing worth looking forward to.',
        category: MemoryCategory.idea,
        source: 'Saved from a note',
        createdAt: now.subtract(const Duration(days: 18)),
        updatedAt: now.subtract(const Duration(days: 18)),
      ),
    ];
  }

  List<Conversation> _demoConversations() {
    final now = DateTime.now();
    final first = Conversation(
      id: newId('conv'),
      title: 'A quieter way to start the day',
      createdAt: now.subtract(const Duration(hours: 6)),
      updatedAt: now.subtract(const Duration(hours: 5, minutes: 42)),
      messages: [
        Message(
          id: newId('msg'),
          role: MessageRole.user,
          content: 'I want my mornings to feel less reactive.',
          createdAt: now.subtract(const Duration(hours: 6)),
        ),
        Message(
          id: newId('msg'),
          role: MessageRole.assistant,
          content:
              'Then give the first ten minutes a shape. No feeds, no inbox — just one thing you’re looking forward to and one thing you want to move forward. I can turn that into a short spoken check-in. Want to try it tomorrow?',
          createdAt: now.subtract(const Duration(hours: 5, minutes: 58)),
        ),
        Message(
          id: newId('msg'),
          role: MessageRole.user,
          content: 'Yes. Keep it under two minutes.',
          createdAt: now.subtract(const Duration(hours: 5, minutes: 50)),
        ),
        Message(
          id: newId('msg'),
          role: MessageRole.assistant,
          content:
              'Done. Two minutes, earbuds only, no screen. I’ll ask one question and then get out of your way.',
          createdAt: now.subtract(const Duration(hours: 5, minutes: 42)),
        ),
      ],
    );

    final second = Conversation(
      id: newId('conv'),
      title: 'Being honest about the prototype',
      createdAt: now.subtract(const Duration(days: 1, hours: 4)),
      updatedAt: now.subtract(const Duration(days: 1, hours: 3, minutes: 40)),
      messages: [
        Message(
          id: newId('msg'),
          role: MessageRole.user,
          content: 'How do I describe this without overpromising?',
          createdAt: now.subtract(const Duration(days: 1, hours: 4)),
        ),
        Message(
          id: newId('msg'),
          role: MessageRole.assistant,
          content:
              'Say what is true: it works with the earbuds you already own, it is audio-first, and the intelligence lives in the app and cloud — not inside the buds. Then show the parts that already feel real: interruption, memory with consent, and voice notes.',
          createdAt: now.subtract(const Duration(days: 1, hours: 3, minutes: 40)),
        ),
      ],
    );

    final third = Conversation(
      id: newId('conv'),
      title: 'A few phrases for Lisbon',
      createdAt: now.subtract(const Duration(days: 3, hours: 2)),
      updatedAt: now.subtract(const Duration(days: 3, hours: 1, minutes: 55)),
      messages: [
        Message(
          id: newId('msg'),
          role: MessageRole.user,
          content: 'Translate “where is the nearest train station” into Portuguese.',
          createdAt: now.subtract(const Duration(days: 3, hours: 2)),
        ),
        Message(
          id: newId('msg'),
          role: MessageRole.assistant,
          content:
              '“Onde fica a estação de trem mais próxima?” I can say it again more slowly before your trip.',
          createdAt: now.subtract(const Duration(days: 3, hours: 1, minutes: 55)),
        ),
      ],
    );

    return [first, second, third];
  }

  List<VoiceNote> _demoNotes() {
    final now = DateTime.now();
    return [
      VoiceNote(
        id: newId('note'),
        title: 'Evening light',
        transcript:
            'I want to remember the feeling of the light this evening. Everything was quiet, and the city sounded like it was breathing.',
        duration: const Duration(minutes: 1, seconds: 24),
        createdAt: now.subtract(const Duration(hours: 9)),
      ),
      VoiceNote(
        id: newId('note'),
        title: 'Tomorrow, three things',
        transcript:
            'Three things for tomorrow: finish the onboarding flow, call the supplier, and find a quieter way to explain why this is audio-first.',
        duration: const Duration(seconds: 47),
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
      ),
      VoiceNote(
        id: newId('note'),
        title: 'What the feedback felt like',
        transcript:
            'The best feedback today was that it feels less like a chatbot and more like a room you can talk in.',
        duration: const Duration(minutes: 2, seconds: 6),
        createdAt: now.subtract(const Duration(days: 2, hours: 6)),
      ),
    ];
  }

  List<Reminder> _demoReminders() {
    final now = DateTime.now();
    return [
      Reminder(
        id: newId('rem'),
        title: 'Review the onboarding copy',
        dueAt: DateTime(now.year, now.month, now.day, 17),
      ),
      Reminder(
        id: newId('rem'),
        title: 'Call the acoustics supplier',
        dueAt: DateTime(now.year, now.month, now.day + 1, 11),
      ),
      Reminder(
        id: newId('rem'),
        title: 'Take a proper lunch break',
        dueAt: DateTime(now.year, now.month, now.day, 13),
        done: true,
      ),
    ];
  }
}
