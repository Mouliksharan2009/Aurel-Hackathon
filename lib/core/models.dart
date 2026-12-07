import 'dart:math';

import 'package:flutter/material.dart';

import 'aurel_languages.dart';

enum MemoryCategory {
  idea('Idea', '✦'),
  preference('Preference', '◐'),
  person('Person', '○'),
  work('Work', '◇'),
  note('Note', '·');

  const MemoryCategory(this.label, this.glyph);
  final String label;
  final String glyph;

  static MemoryCategory fromName(String? name) => values.firstWhere(
        (c) => c.name == name,
        orElse: () => MemoryCategory.note,
      );
}

enum MessageRole { user, assistant }

enum ResponseStyle {
  concise('Concise', 'Short answers. Best for quick moments.'),
  balanced('Balanced', 'A little context, without the lecture.'),
  detailed('Detailed', 'More depth when you have time.');

  const ResponseStyle(this.label, this.description);
  final String label;
  final String description;

  static ResponseStyle fromName(String? name) => values.firstWhere(
        (s) => s.name == name,
        orElse: () => ResponseStyle.balanced,
      );
}

enum Plan {
  free('AUREL Free'),
  plus('AI Plus');

  const Plan(this.label);
  final String label;
}

enum AudioRoute {
  earbuds('Bluetooth audio'),
  speaker('Phone speaker'),
  wired('Wired headset'),
  usb('USB audio'),
  none('No audio device');

  const AudioRoute(this.label);
  final String label;
}

String newId(String prefix) {
  final random = Random.secure();
  final suffix = List.generate(6, (_) => random.nextInt(16).toRadixString(16)).join();
  return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$suffix';
}

class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.content,
    required this.category,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String content;
  final MemoryCategory category;
  final String source;
  final DateTime createdAt;
  final DateTime updatedAt;

  MemoryItem copyWith({
    String? content,
    MemoryCategory? category,
    DateTime? updatedAt,
  }) {
    return MemoryItem(
      id: id,
      content: content ?? this.content,
      category: category ?? this.category,
      source: source,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'category': category.name,
        'source': source,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory MemoryItem.fromJson(Map<String, dynamic> json) => MemoryItem(
        id: json['id'] as String,
        content: json['content'] as String,
        category: MemoryCategory.fromName(json['category'] as String?),
        source: json['source'] as String? ?? 'Saved by you',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

class Message {
  const Message({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final MessageRole role;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        role: MessageRole.values.firstWhere(
          (r) => r.name == json['role'],
          orElse: () => MessageRole.assistant,
        ),
        content: json['content'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<Message> messages;
  final DateTime createdAt;
  final DateTime updatedAt;

  Message? get lastMessage => messages.isEmpty ? null : messages.last;

  Conversation copyWith({
    String? title,
    List<Message>? messages,
    DateTime? updatedAt,
  }) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      messages: messages ?? this.messages,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'messages': messages.map((m) => m.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: json['id'] as String,
        title: json['title'] as String,
        messages: (json['messages'] as List)
            .map((m) => Message.fromJson(m as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

class VoiceNote {
  const VoiceNote({
    required this.id,
    required this.title,
    required this.transcript,
    required this.duration,
    required this.createdAt,
    this.audioRetained = false,
  });

  final String id;
  final String title;
  final String transcript;
  final Duration duration;
  final DateTime createdAt;
  final bool audioRetained;

  VoiceNote copyWith({
    String? title,
    String? transcript,
    Duration? duration,
  }) {
    return VoiceNote(
      id: id,
      title: title ?? this.title,
      transcript: transcript ?? this.transcript,
      duration: duration ?? this.duration,
      createdAt: createdAt,
      audioRetained: audioRetained,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'transcript': transcript,
        'duration': duration.inMilliseconds,
        'createdAt': createdAt.toIso8601String(),
        'audioRetained': audioRetained,
      };

  factory VoiceNote.fromJson(Map<String, dynamic> json) => VoiceNote(
        id: json['id'] as String,
        title: json['title'] as String,
        transcript: json['transcript'] as String,
        duration: Duration(milliseconds: json['duration'] as int),
        createdAt: DateTime.parse(json['createdAt'] as String),
        audioRetained: json['audioRetained'] as bool? ?? false,
      );
}

class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.dueAt,
    this.done = false,
  });

  final String id;
  final String title;
  final DateTime? dueAt;
  final bool done;

  Reminder copyWith({bool? done}) => Reminder(
        id: id,
        title: title,
        dueAt: dueAt,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dueAt': dueAt?.toIso8601String(),
        'done': done,
      };

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
        id: json['id'] as String,
        title: json['title'] as String,
        dueAt: json['dueAt'] == null ? null : DateTime.parse(json['dueAt'] as String),
        done: json['done'] as bool? ?? false,
      );
}

class Usage {
  const Usage({
    required this.voiceSecondsUsed,
    required this.textMessagesUsed,
    required this.plan,
    required this.periodStart,
    required this.periodEnd,
    this.transcriptionSecondsUsed = 0,
    this.transcriptionLimitSeconds = 600,
  });

  final int voiceSecondsUsed;
  final int textMessagesUsed;
  final int transcriptionSecondsUsed;
  final int transcriptionLimitSeconds;
  final Plan plan;
  final DateTime periodStart;
  final DateTime periodEnd;

  int get voiceLimitSeconds => plan == Plan.plus ? 600 * 60 : 30 * 60;
  int get textLimit => plan == Plan.plus ? 1000 : 50;
  double get voiceProgress => (voiceSecondsUsed / voiceLimitSeconds).clamp(0, 1);
  double get textProgress => (textMessagesUsed / textLimit).clamp(0, 1);
  double get transcriptionProgress =>
      (transcriptionSecondsUsed / transcriptionLimitSeconds).clamp(0, 1);
  bool get voiceExhausted => voiceSecondsUsed >= voiceLimitSeconds;
  bool get textExhausted => textMessagesUsed >= textLimit;
  int get voiceMinutesRemaining => ((voiceLimitSeconds - voiceSecondsUsed) / 60).ceil().clamp(0, 100000);
  int get transcriptionMinutesRemaining =>
      ((transcriptionLimitSeconds - transcriptionSecondsUsed) / 60).ceil().clamp(0, 100000);

  Usage copyWith({
    int? voiceSecondsUsed,
    int? textMessagesUsed,
    int? transcriptionSecondsUsed,
    int? transcriptionLimitSeconds,
    Plan? plan,
    DateTime? periodStart,
    DateTime? periodEnd,
  }) {
    return Usage(
      voiceSecondsUsed: voiceSecondsUsed ?? this.voiceSecondsUsed,
      textMessagesUsed: textMessagesUsed ?? this.textMessagesUsed,
      transcriptionSecondsUsed:
          transcriptionSecondsUsed ?? this.transcriptionSecondsUsed,
      transcriptionLimitSeconds:
          transcriptionLimitSeconds ?? this.transcriptionLimitSeconds,
      plan: plan ?? this.plan,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
    );
  }

  Map<String, dynamic> toJson() => {
        'voiceSecondsUsed': voiceSecondsUsed,
        'textMessagesUsed': textMessagesUsed,
        'transcriptionSecondsUsed': transcriptionSecondsUsed,
        'transcriptionLimitSeconds': transcriptionLimitSeconds,
        'plan': plan.name,
        'periodStart': periodStart.toIso8601String(),
        'periodEnd': periodEnd.toIso8601String(),
      };

  factory Usage.fromJson(Map<String, dynamic> json) => Usage(
        voiceSecondsUsed: json['voiceSecondsUsed'] as int,
        textMessagesUsed: json['textMessagesUsed'] as int,
        transcriptionSecondsUsed: json['transcriptionSecondsUsed'] as int? ?? 0,
        transcriptionLimitSeconds:
            json['transcriptionLimitSeconds'] as int? ?? 600,
        plan: Plan.values.firstWhere(
          (p) => p.name == json['plan'],
          orElse: () => Plan.free,
        ),
        periodStart: DateTime.parse(json['periodStart'] as String),
        periodEnd: DateTime.parse(json['periodEnd'] as String),
      );
}

class BluetoothDevice {
  const BluetoothDevice({
    required this.connected,
    required this.name,
    required this.route,
    required this.codec,
    required this.battery,
    required this.micRouteVerified,
    this.ancSupported = false,
    this.eqSupported = false,
    this.gestureSupported = false,
    this.inputName = 'Unknown input',
    this.inputRoute = 'Unknown',
    this.bluetoothPermissionDenied = false,
    this.isScoOn = false,
    this.isSpeakerphoneOn = false,
    this.audioMode = 'normal',
    this.source = 'unknown',
    this.updatedAt,
  });

  /// True when an external output is currently the active Android route.
  final bool connected;
  final String name;
  final AudioRoute route;

  /// Human-readable link/profile summary, not a guaranteed codec.
  final String codec;
  final int? battery;
  final bool micRouteVerified;
  final bool ancSupported;
  final bool eqSupported;
  final bool gestureSupported;
  final String inputName;
  final String inputRoute;
  final bool bluetoothPermissionDenied;
  final bool isScoOn;
  final bool isSpeakerphoneOn;
  final String audioMode;
  final String source;
  final DateTime? updatedAt;

  bool get isExternal =>
      connected &&
      (route == AudioRoute.earbuds ||
          route == AudioRoute.wired ||
          route == AudioRoute.usb);

  bool get isBluetooth => connected && route == AudioRoute.earbuds;

  bool get batteryAvailable => battery != null && battery! >= 0;

  const BluetoothDevice.unknown()
      : connected = false,
        name = 'Checking audio route…',
        route = AudioRoute.none,
        codec = '—',
        battery = null,
        micRouteVerified = false,
        ancSupported = false,
        eqSupported = false,
        gestureSupported = false,
        inputName = 'Unknown input',
        inputRoute = 'Unknown',
        bluetoothPermissionDenied = false,
        isScoOn = false,
        isSpeakerphoneOn = false,
        audioMode = 'normal',
        source = 'unknown',
        updatedAt = null;

  BluetoothDevice copyWith({
    bool? connected,
    AudioRoute? route,
    String? name,
    String? codec,
    int? battery,
    bool? micRouteVerified,
    bool? bluetoothPermissionDenied,
    String? inputName,
    String? inputRoute,
    bool? isScoOn,
    bool? isSpeakerphoneOn,
    String? audioMode,
    String? source,
    DateTime? updatedAt,
  }) {
    return BluetoothDevice(
      connected: connected ?? this.connected,
      name: name ?? this.name,
      route: route ?? this.route,
      codec: codec ?? this.codec,
      battery: battery ?? this.battery,
      micRouteVerified: micRouteVerified ?? this.micRouteVerified,
      ancSupported: ancSupported,
      eqSupported: eqSupported,
      gestureSupported: gestureSupported,
      inputName: inputName ?? this.inputName,
      inputRoute: inputRoute ?? this.inputRoute,
      bluetoothPermissionDenied:
          bluetoothPermissionDenied ?? this.bluetoothPermissionDenied,
      isScoOn: isScoOn ?? this.isScoOn,
      isSpeakerphoneOn: isSpeakerphoneOn ?? this.isSpeakerphoneOn,
      audioMode: audioMode ?? this.audioMode,
      source: source ?? this.source,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'connected': connected,
        'name': name,
        'route': route.name,
        'codec': codec,
        'battery': battery,
        'micRouteVerified': micRouteVerified,
        'inputName': inputName,
        'inputRoute': inputRoute,
        'bluetoothPermissionDenied': bluetoothPermissionDenied,
        'isScoOn': isScoOn,
        'isSpeakerphoneOn': isSpeakerphoneOn,
        'audioMode': audioMode,
        'source': source,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory BluetoothDevice.fromJson(Map<String, dynamic> json) => BluetoothDevice(
        connected: json['connected'] as bool? ?? false,
        name: json['name'] as String? ?? 'Audio route',
        route: AudioRoute.values.firstWhere(
          (r) => r.name == json['route'],
          orElse: () => AudioRoute.none,
        ),
        codec: json['codec'] as String? ?? '—',
        battery: json['battery'] as int?,
        micRouteVerified: json['micRouteVerified'] as bool? ?? false,
        inputName: json['inputName'] as String? ?? 'Unknown input',
        inputRoute: json['inputRoute'] as String? ?? 'Unknown',
        bluetoothPermissionDenied:
            json['bluetoothPermissionDenied'] as bool? ?? false,
        isScoOn: json['isScoOn'] as bool? ?? false,
        isSpeakerphoneOn: json['isSpeakerphoneOn'] as bool? ?? false,
        audioMode: json['audioMode'] as String? ?? 'normal',
        source: json['source'] as String? ?? 'unknown',
        updatedAt: json['updatedAt'] == null
            ? null
            : DateTime.tryParse(json['updatedAt'] as String),
      );
}

class AurelSettings {
  const AurelSettings({
    this.memoryEnabled = true,
    this.saveVoiceTranscripts = true,
    this.responseStyle = ResponseStyle.balanced,
    this.voiceId = 'aurel',
    this.language = 'en-IN',
    this.speakingSpeed = 1.0,
    this.proactive = false,
    this.notificationsEnabled = true,
    this.analyticsEnabled = false,
    this.retainAudio = false,
    this.darkMode = true,
    this.simulatedDeviceConnected = true,
    this.soundProfile = 'Balanced',
    this.eqBands = const [0, 0, 0, 0, 0],
    this.duckOtherAudio = true,
  });

  final bool memoryEnabled;
  final bool saveVoiceTranscripts;
  final ResponseStyle responseStyle;
  final String voiceId;
  final String language;
  final double speakingSpeed;
  final bool proactive;
  final bool notificationsEnabled;
  final bool analyticsEnabled;
  final bool retainAudio;
  final bool darkMode;
  final bool simulatedDeviceConnected;
  final String soundProfile;
  final List<double> eqBands;
  final bool duckOtherAudio;

  AurelSettings copyWith({
    bool? memoryEnabled,
    bool? saveVoiceTranscripts,
    ResponseStyle? responseStyle,
    String? voiceId,
    String? language,
    double? speakingSpeed,
    bool? proactive,
    bool? notificationsEnabled,
    bool? analyticsEnabled,
    bool? retainAudio,
    bool? darkMode,
    bool? simulatedDeviceConnected,
    String? soundProfile,
    List<double>? eqBands,
    bool? duckOtherAudio,
  }) {
    return AurelSettings(
      memoryEnabled: memoryEnabled ?? this.memoryEnabled,
      saveVoiceTranscripts: saveVoiceTranscripts ?? this.saveVoiceTranscripts,
      responseStyle: responseStyle ?? this.responseStyle,
      voiceId: voiceId ?? this.voiceId,
      language: language ?? this.language,
      speakingSpeed: speakingSpeed ?? this.speakingSpeed,
      proactive: proactive ?? this.proactive,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
      retainAudio: retainAudio ?? this.retainAudio,
      darkMode: darkMode ?? this.darkMode,
      simulatedDeviceConnected: simulatedDeviceConnected ?? this.simulatedDeviceConnected,
      soundProfile: soundProfile ?? this.soundProfile,
      eqBands: eqBands ?? this.eqBands,
      duckOtherAudio: duckOtherAudio ?? this.duckOtherAudio,
    );
  }

  Map<String, dynamic> toJson() => {
        'memoryEnabled': memoryEnabled,
        'saveVoiceTranscripts': saveVoiceTranscripts,
        'responseStyle': responseStyle.name,
        'voiceId': voiceId,
        'language': language,
        'speakingSpeed': speakingSpeed,
        'proactive': proactive,
        'notificationsEnabled': notificationsEnabled,
        'analyticsEnabled': analyticsEnabled,
        'retainAudio': retainAudio,
        'darkMode': darkMode,
        'simulatedDeviceConnected': simulatedDeviceConnected,
        'soundProfile': soundProfile,
        'eqBands': eqBands,
        'duckOtherAudio': duckOtherAudio,
      };

  factory AurelSettings.fromJson(Map<String, dynamic> json) => AurelSettings(
        memoryEnabled: json['memoryEnabled'] as bool? ?? true,
        saveVoiceTranscripts: json['saveVoiceTranscripts'] as bool? ?? true,
        responseStyle: ResponseStyle.fromName(json['responseStyle'] as String?),
        voiceId: json['voiceId'] as String? ?? 'aurel',
        // Persisted values from older builds may be display names, short
        // codes, or a language Sarvam cannot speak. Keep the stored preference
        // canonical so the selected spoken language never changes silently.
        language: AurelLanguages.code(json['language'] as String? ?? 'en-IN'),
        speakingSpeed: (json['speakingSpeed'] as num?)?.toDouble() ?? 1.0,
        proactive: json['proactive'] as bool? ?? false,
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
        analyticsEnabled: json['analyticsEnabled'] as bool? ?? false,
        retainAudio: json['retainAudio'] as bool? ?? false,
        darkMode: json['darkMode'] as bool? ?? true,
        simulatedDeviceConnected: json['simulatedDeviceConnected'] as bool? ?? true,
        soundProfile: json['soundProfile'] as String? ?? 'Balanced',
        eqBands: (json['eqBands'] as List?)?.map((e) => (e as num).toDouble()).toList() ??
            const [0, 0, 0, 0, 0],
        duckOtherAudio: json['duckOtherAudio'] as bool? ?? true,
      );
}

String formatDuration(Duration d) {
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

String relativeDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return '$diff days ago';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[date.month - 1]} ${date.day}';
}

String clockLabel(DateTime date) {
  final hour = date.hour == 0 ? 12 : (date.hour > 12 ? date.hour - 12 : date.hour);
  final minute = date.minute.toString().padLeft(2, '0');
  final suffix = date.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $suffix';
}

String greetingForHour(int hour) {
  if (hour < 5) return 'Still up';
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

IconData categoryIcon(MemoryCategory category) {
  switch (category) {
    case MemoryCategory.idea:
      return Icons.lightbulb_outline_rounded;
    case MemoryCategory.preference:
      return Icons.tune_rounded;
    case MemoryCategory.person:
      return Icons.person_outline_rounded;
    case MemoryCategory.work:
      return Icons.work_outline_rounded;
    case MemoryCategory.note:
      return Icons.sticky_note_2_outlined;
  }
}
