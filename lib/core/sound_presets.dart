class SoundPresets {
  static const Map<String, List<double>> values = {
    'Balanced': [0, 0, 0, 0, 0],
    'Bass': [4.5, 3.0, 0.0, -1.0, -1.5],
    'Vocal': [-2.0, 1.0, 3.0, 2.0, -0.5],
    'Custom': [0, 0, 0, 0, 0],
  };

  static const Map<String, String> descriptions = {
    'Balanced': 'Even, open, easy for hours.',
    'Bass': 'More weight in the low end.',
    'Vocal': 'Forward speech, softer edges.',
    'Custom': 'Your own five-band shape.',
  };

  static const List<String> bands = ['60', '240', '1k', '3k', '12k'];

  static List<double> forName(String name, [List<double>? custom]) {
    if (name == 'Custom') return custom ?? values['Custom']!;
    return values[name] ?? values['Balanced']!;
  }
}
