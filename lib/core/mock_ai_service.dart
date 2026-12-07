import 'dart:math';

import 'package:intl/intl.dart';

import 'models.dart';

/// A deterministic, offline stand-in for the production AI provider layer.
///
/// Every response is generated locally. The UI marks demo behaviour so the
/// prototype never pretends to be calling a live model. Swap this class for a
/// backend-backed implementation of the same methods without touching screens.
class MockAiService {
  MockAiService();

  final Random _random = Random();

  static const List<VoiceTurn> voiceTurns = [
    VoiceTurn(
      user: 'What should I focus on today?',
      assistant:
          'Just one thing: finish the AUREL voice session flow. You already have the visual direction. Give it a focused hour, then stop and test it with someone else. Want me to save that as today’s intention?',
    ),
    VoiceTurn(
      user: 'Translate “where is the nearest station” into Hindi.',
      assistant:
          'In Hindi: “सबसे नज़दीकी स्टेशन कहाँ है?” I can say it again more slowly, or play it on your earbuds.',
    ),
    VoiceTurn(
      user: 'Save this idea: a daily briefing built from my own notes.',
      assistant:
          'I’ve drafted a memory: “Explore a daily briefing that weaves together saved notes, reminders and chosen news sources.” You can review it in Memory before anything is stored.',
    ),
    VoiceTurn(
      user: 'I keep forgetting to stretch.',
      assistant:
          'Let’s make it lighter. I can nudge you at four in the afternoon with a two-minute stretch. Would you like me to draft that reminder for you to confirm?',
    ),
    VoiceTurn(
      user: 'How do I sound on these earbuds?',
      assistant:
          'Your microphone is clear, with a little room noise behind it. The earbud mic is active rather than the phone mic. If you move somewhere quieter, I can hear you more easily.',
    ),
    VoiceTurn(
      user: 'Tell me something good.',
      assistant:
          'Somewhere in the last century, someone realised you could make a room feel larger with a single sustained note. Sound is one of the few things that changes a space without touching it.',
    ),
  ];

  VoiceTurn nextVoiceTurn() => voiceTurns[_random.nextInt(voiceTurns.length)];

  Stream<String> streamReply({
    required String prompt,
    required ResponseStyle style,
    List<Message> history = const [],
  }) async* {
    final reply = replyTo(prompt, style: style, history: history);
    final tokens = reply.split(' ');
    for (var i = 0; i < tokens.length; i++) {
      yield '${tokens[i]}${i == tokens.length - 1 ? '' : ' '}';
      await Future<void>.delayed(const Duration(milliseconds: 32));
    }
  }

  String replyTo(
    String prompt, {
    required ResponseStyle style,
    List<Message> history = const [],
  }) {
    final q = prompt.toLowerCase().trim();

    if (q.isEmpty) {
      return 'I’m listening. What’s on your mind?';
    }

    if (_containsAny(q, ['hello', 'hey aurel', 'hi aurel', 'good morning', 'good evening'])) {
      final hour = DateTime.now().hour;
      final time = hour < 12 ? 'morning' : (hour < 17 ? 'afternoon' : 'evening');
      return _fitStyle(
        'Good $time. I’m here whenever you want to talk, think out loud, or save something before it disappears. What’s one thing you want to make easier today?',
        style,
      );
    }

    if (_containsAny(q, ['who are you', 'what are you', 'your name'])) {
      return _fitStyle(
        'I’m AUREL — an audio-first companion that lives through your earbuds. I’m built for short, useful conversations, remembering only what you ask me to remember, and getting out of the way when you’re done.',
        style,
      );
    }

    if (_containsAny(q, ['what can you do', 'help me with', 'capabilities'])) {
      return _fitStyle(
        'I can talk with you hands-free, turn a thought into a note, translate something you say, summarise text you give me, and keep a memory you explicitly approve. I can also show you what your earbuds are actually doing when audio misbehaves.',
        style,
      );
    }

    if (_containsAny(q, ['joke', 'funny'])) {
      return _fitStyle(
        'I asked my earbuds for a joke. They said the delivery was a little muffled. I’ll keep my day job.',
        style,
      );
    }

    if (q.contains('capital of france')) {
      return _fitStyle(
        'Paris. If you want the longer story, I can tell you how it became the capital — but for now, Paris.',
        style,
      );
    }

    if (_containsAny(q, ['weather', 'temperature', 'rain today'])) {
      return _fitStyle(
        'I can’t see live weather in this prototype, and I don’t want to guess. Once a weather source is connected with your permission, I can give you a short spoken briefing instead of a screen full of numbers.',
        style,
      );
    }

    if (_containsAny(q, ['time', 'date today', 'what day'])) {
      final now = DateTime.now();
      return 'It’s ${DateFormat.jm().format(now)} on ${DateFormat('EEEE, d MMMM').format(now)}.';
    }

    if (q.contains('translate')) {
      return _fitStyle(
        'I can take that to the Translator so you can hear and read it side by side. The demo phrasebook includes a few common travel phrases; a connected provider will handle everything else.',
        style,
      );
    }

    if (_containsAny(q, ['summarise', 'summarize', 'summary', 'key points'])) {
      return _fitStyle(
        'I’d keep the summary to three layers: the single idea, the evidence behind it, and the next action. You can paste the text into Summaries and I’ll produce a short version you can hear or save.',
        style,
      );
    }

    if (_containsAny(q, ['remember', 'save this', 'memory', 'don’t forget', 'dont forget'])) {
      return _fitStyle(
        'I can keep that as a memory, but I’ll show you the exact wording first. Open the message menu and choose “Save to memory”, or add it directly from the Memory tab — nothing is stored silently.',
        style,
      );
    }

    if (_containsAny(q, ['briefing', 'catch me up', 'my day'])) {
      return _fitStyle(
        'Your day, briefly: two reminders are open, one note mentions the AUREL prototype, and your voice allowance resets in eleven days. A full daily briefing is a Phase 2 preview — you can set it up from Quick actions.',
        style,
      );
    }

    if (_containsAny(q, ['remind', 'reminder', 'task'])) {
      return _fitStyle(
        'I can draft a reminder for you to confirm. Tell me what to remember and when — for example, “stretch at 4 PM” — and I’ll repeat the details back before saving.',
        style,
      );
    }

    if (_containsAny(q, ['translate', 'language', 'spanish', 'hindi', 'french', 'japanese'])) {
      return _fitStyle(
        'I can handle that in Translator. Choose a target language, speak or type, and I’ll show the original and translation together. I’ll label the result as machine translation so you can correct it if needed.',
        style,
      );
    }

    if (_containsAny(q, ['sleep', 'tired', 'can’t focus', 'cant focus', 'overwhelmed', 'stressed'])) {
      return _fitStyle(
        'Let’s lower the volume on the list. Pick the one item that would make tomorrow easier, not the ten that feel urgent. I can hold the rest in a note while you focus on that one. Want me to capture the others?',
        style,
      );
    }

    if (_containsAny(q, ['what do you think', 'should i', 'advice'])) {
      return _fitStyle(
        'My instinct: choose the option that gives you information fastest. A small, reversible test beats a perfect plan you can’t start. If you tell me the two options, I can help you name the trade-offs without turning it into a speech.',
        style,
      );
    }

    final recentContext = history.where((m) => m.role == MessageRole.user).length;
    return _fitStyle(
      recentContext > 3
          ? 'Staying with that: the useful next step is to make it concrete. What would a small version look like this week? If it helps, I can turn your answer into a note or a reminder.'
          : 'Here’s the short version: decide what “good enough” looks like, then give it a small, protected block of time. I can help you capture the follow-ups, set a reminder, or talk it through — whichever is lighter.',
      style,
    );
  }

  String _fitStyle(String base, ResponseStyle style) {
    switch (style) {
      case ResponseStyle.concise:
        final sentence = base.split(RegExp(r'(?<=[.!?])\s+')).first;
        return sentence;
      case ResponseStyle.balanced:
        return base;
      case ResponseStyle.detailed:
        return '$base\n\nI’d keep three things in view: what you actually need, what can be decided later, and what would make the next step feel smaller. If you want, I can store that context for this conversation only.';
    }
  }

  bool _containsAny(String source, List<String> needles) {
    return needles.any(source.contains);
  }

  static const Map<String, Map<String, String>> _phrasebook = {
    'where is the nearest train station?': {
      'Hindi': 'सबसे नज़दीकी ट्रेन स्टेशन कहाँ है?',
      'Spanish': '¿Dónde está la estación de tren más cercana?',
      'French': 'Où se trouve la gare la plus proche ?',
      'Japanese': '最寄りの駅はどこですか？',
      'Tamil': 'அருகிலுள்ள ரயில் நிலையம் எங்கே?',
      'Telugu': 'సమీపంలోని రైల్వే స్టేషన్ ఎక్కడ ఉంది?',
      'German': 'Wo ist der nächste Bahnhof?',
    },
    'hello, how are you?': {
      'Hindi': 'नमस्ते, आप कैसे हैं?',
      'Spanish': 'Hola, ¿cómo estás?',
      'French': 'Bonjour, comment allez-vous ?',
      'Japanese': 'こんにちは、お元気ですか？',
      'Tamil': 'வணக்கம், நீங்கள் எப்படி இருக்கிறீர்கள்?',
      'Telugu': 'నమస్కారం, మీరు ఎలా ఉన్నారు?',
      'German': 'Hallo, wie geht es dir?',
    },
    'could you help me, please?': {
      'Hindi': 'क्या आप मेरी मदद कर सकते हैं?',
      'Spanish': '¿Podría ayudarme, por favor?',
      'French': 'Pourriez-vous m’aider, s’il vous plaît ?',
      'Japanese': '手伝っていただけますか？',
      'Tamil': 'தயவுசெய்து எனக்கு உதவ முடியுமா?',
      'Telugu': 'దయచేసి నాకు సహాయం చేయగలరా?',
      'German': 'Könnten Sie mir bitte helfen?',
    },
    'i would like a coffee.': {
      'Hindi': 'मुझे एक कॉफ़ी चाहिए।',
      'Spanish': 'Quisiera un café.',
      'French': 'Je voudrais un café.',
      'Japanese': 'コーヒーを一杯ください。',
      'Tamil': 'எனக்கு ஒரு காபி வேண்டும்.',
      'Telugu': 'నాకు ఒక కాఫీ కావాలి.',
      'German': 'Ich hätte gern einen Kaffee.',
    },
    'thank you so much.': {
      'Hindi': 'बहुत बहुत धन्यवाद।',
      'Spanish': 'Muchas gracias.',
      'French': 'Merci beaucoup.',
      'Japanese': 'どうもありがとうございます。',
      'Tamil': 'மிக்க நன்றி.',
      'Telugu': 'చాలా ధన్యవాదాలు.',
      'German': 'Vielen Dank.',
    },
    'good morning.': {
      'Hindi': 'सुप्रभात।',
      'Spanish': 'Buenos días.',
      'French': 'Bonjour.',
      'Japanese': 'おはようございます。',
      'Tamil': 'காலை வணக்கம்.',
      'Telugu': 'శుభోదయం.',
      'German': 'Guten Morgen.',
    },
  };

  static const List<String> translationExamples = [
    'Where is the nearest train station?',
    'Hello, how are you?',
    'Could you help me, please?',
    'I would like a coffee.',
    'Thank you so much.',
    'Good morning.',
  ];

  String? translate(String input, String targetLanguage) {
    final normalized = input.trim().toLowerCase();
    final phrase = _phrasebook[normalized];
    if (phrase == null) return null;
    return phrase[targetLanguage];
  }

  String demoTranscript() {
    const transcripts = [
      'I want to remember the feeling of the light this evening. Everything was quiet, and the city sounded like it was breathing.',
      'Three things for tomorrow: finish the onboarding flow, call the supplier, and find a quieter way to explain why this is audio-first.',
      'An idea for the briefing: start with one thing worth looking forward to, then the practical bits. Keep the whole thing under three minutes.',
      'The best feedback today was that it feels less like a chatbot and more like a room you can talk in.',
    ];
    return transcripts[_random.nextInt(transcripts.length)];
  }

  SummaryResult summarize(String text, SummaryLength length) {
    final clean = text.trim();
    if (clean.length < 40) {
      return const SummaryResult(
        summary: 'There isn’t enough text to summarise yet. Add a little more context and try again.',
        keyPoints: [],
        actionItems: [],
      );
    }

    final sentences = clean
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.length > 24)
        .toList();

    if (sentences.length < 2) {
      return SummaryResult(
        summary: clean,
        keyPoints: [clean],
        actionItems: const [],
      );
    }

    const stopWords = {
      'the', 'a', 'an', 'and', 'or', 'but', 'is', 'are', 'was', 'were', 'to', 'of', 'in', 'on',
      'for', 'with', 'as', 'at', 'by', 'from', 'that', 'this', 'it', 'be', 'been', 'you', 'we',
      'they', 'i', 'can', 'will', 'would', 'could', 'should', 'has', 'have', 'had', 'not', 'so',
    };

    final frequencies = <String, int>{};
    for (final sentence in sentences) {
      for (final word in sentence.toLowerCase().split(RegExp(r'[^a-z0-9]+'))) {
        if (word.length < 3 || stopWords.contains(word)) continue;
        frequencies[word] = (frequencies[word] ?? 0) + 1;
      }
    }

    final scores = <MapEntry<int, double>>[];
    for (var i = 0; i < sentences.length; i++) {
      final words = sentences[i].toLowerCase().split(RegExp(r'[^a-z0-9]+'));
      var score = 0.0;
      for (final word in words) {
        score += (frequencies[word] ?? 0).toDouble();
      }
      score = score / max(1, words.length);
      if (i == 0) score += 2;
      scores.add(MapEntry(i, score));
    }
    scores.sort((a, b) => b.value.compareTo(a.value));

    final count = switch (length) {
      SummaryLength.brief => min(2, sentences.length),
      SummaryLength.standard => min(3, sentences.length),
      SummaryLength.detailed => min(5, sentences.length),
    };

    final chosen = scores.take(count).map((e) => e.key).toList()..sort();
    final summary = chosen.map((i) => sentences[i]).join(' ');

    final points = <String>[];
    for (final i in chosen.take(3)) {
      final sentence = sentences[i];
      points.add(sentence.length > 92 ? '${sentence.substring(0, 89)}…' : sentence);
    }

    final actions = sentences
        .where((s) => RegExp(r'\b(need to|should|must|remember|plan to|make sure|could)\b', caseSensitive: false).hasMatch(s))
        .take(3)
        .map((s) => s.length > 96 ? '${s.substring(0, 93)}…' : s)
        .toList();

    return SummaryResult(
      summary: summary,
      keyPoints: points,
      actionItems: actions,
    );
  }

  String buildBriefing({
    required List<Reminder> reminders,
    required List<VoiceNote> notes,
    required bool includeNotes,
    required bool includeReminders,
    required bool includeWeather,
  }) {
    final parts = <String>[];
    parts.add('Good ${DateTime.now().hour < 17 ? 'afternoon' : 'evening'}. Here’s your AUREL briefing.');

    if (includeReminders) {
      final open = reminders.where((r) => !r.done).toList();
      if (open.isEmpty) {
        parts.add('You have no open reminders. A rare and beautiful thing.');
      } else {
        parts.add('You have ${open.length} open ${open.length == 1 ? 'reminder' : 'reminders'}. ${open.first.title}.');
        if (open.length > 1) {
          parts.add('After that: ${open.skip(1).take(2).map((r) => r.title).join(', and ')}.');
        }
      }
    }

    if (includeNotes && notes.isNotEmpty) {
      parts.add('In your notes, you wrote: ${notes.first.transcript.split('.').first.trim()}.');
    }

    if (includeWeather) {
      parts.add('Weather is not connected in this preview, so I won’t guess at it. Add a permitted source when you’re ready.');
    }

    parts.add('That’s the shape of today. Want me to go deeper on the first item, or keep it short?');
    return parts.join(' ');
  }
}

class VoiceTurn {
  const VoiceTurn({required this.user, required this.assistant});
  final String user;
  final String assistant;
}

enum SummaryLength {
  brief('Brief', '2 sentences'),
  standard('Standard', '3 sentences'),
  detailed('Detailed', '5 sentences');

  const SummaryLength(this.label, this.caption);
  final String label;
  final String caption;
}

class SummaryResult {
  const SummaryResult({
    required this.summary,
    required this.keyPoints,
    required this.actionItems,
  });

  final String summary;
  final List<String> keyPoints;
  final List<String> actionItems;
}
