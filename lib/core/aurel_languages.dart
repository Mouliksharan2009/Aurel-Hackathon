/// Languages that the conversational Sarvam STT/TTS models can speak and
/// understand. Keep this list in sync with `backend/providers.py`
/// (`VOICE_LANGUAGES`).
class AurelLanguage {
  const AurelLanguage(this.name, this.code);

  final String name;
  final String code;
}

abstract final class AurelLanguages {
  static const List<AurelLanguage> supported = [
    AurelLanguage('English', 'en-IN'),
    AurelLanguage('Hindi', 'hi-IN'),
    AurelLanguage('Bengali', 'bn-IN'),
    AurelLanguage('Gujarati', 'gu-IN'),
    AurelLanguage('Kannada', 'kn-IN'),
    AurelLanguage('Malayalam', 'ml-IN'),
    AurelLanguage('Marathi', 'mr-IN'),
    AurelLanguage('Odia', 'od-IN'),
    AurelLanguage('Punjabi', 'pa-IN'),
    AurelLanguage('Tamil', 'ta-IN'),
    AurelLanguage('Telugu', 'te-IN'),
  ];

  static const Map<String, String> _aliases = {
    'en': 'en-IN',
    'english': 'en-IN',
    'hi': 'hi-IN',
    'hindi': 'hi-IN',
    'bn': 'bn-IN',
    'bengali': 'bn-IN',
    'bangla': 'bn-IN',
    'gu': 'gu-IN',
    'gujarati': 'gu-IN',
    'kn': 'kn-IN',
    'kannada': 'kn-IN',
    'ml': 'ml-IN',
    'malayalam': 'ml-IN',
    'mr': 'mr-IN',
    'marathi': 'mr-IN',
    'or': 'od-IN',
    'or-in': 'od-IN',
    'od': 'od-IN',
    'odia': 'od-IN',
    'oriya': 'od-IN',
    'pa': 'pa-IN',
    'punjabi': 'pa-IN',
    'ta': 'ta-IN',
    'tamil': 'ta-IN',
    'te': 'te-IN',
    'telugu': 'te-IN',
  };

  /// Resolves a persisted display name, short code, or BCP-47 code to a
  /// language the live conversation can actually use.
  static String code(String? preference) {
    final raw = (preference ?? '').trim().replaceAll('_', '-');
    if (raw.isEmpty) return 'en-IN';
    final lower = raw.toLowerCase();
    final aliased = _aliases[lower];
    if (aliased != null) return aliased;
    for (final language in supported) {
      if (language.code.toLowerCase() == lower) return language.code;
    }
    // Older builds allowed languages Sarvam cannot speak. Keep those users in
    // a working spoken conversation instead of starting a broken voice model.
    return 'en-IN';
  }

  static String name(String? preference) {
    final resolved = code(preference);
    for (final language in supported) {
      if (language.code == resolved) return language.name;
    }
    return 'English';
  }

  static bool supportsCode(String? code) {
    final raw = (code ?? '').trim().toLowerCase();
    for (final language in supported) {
      if (language.code.toLowerCase() == raw) return true;
    }
    return false;
  }
}
