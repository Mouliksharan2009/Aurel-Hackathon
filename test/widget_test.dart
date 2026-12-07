import 'package:flutter_test/flutter_test.dart';

import 'package:aurel/core/mock_ai_service.dart';
import 'package:aurel/core/models.dart';

void main() {
  final ai = MockAiService();

  test('translation phrasebook returns a target-language phrase', () {
    final result = ai.translate('Where is the nearest train station?', 'Spanish');
    expect(result, isNotNull);
    expect(result, contains('estación'));
  });

  test('unknown translation returns null instead of inventing text', () {
    final result = ai.translate('This phrase is not in the demo book', 'French');
    expect(result, isNull);
  });

  test('summarizer keeps extractive content and respects length', () {
    const text =
        'AUREL is an audio-first companion for everyday earbuds. '
        'The app should let people speak naturally and interrupt easily. '
        'Voice notes turn a thought into an editable transcript. '
        'Memory is opt-in and every memory can be edited or deleted. '
        'Usage must be metered on the server so costs stay predictable.';
    final result = ai.summarize(text, SummaryLength.brief);
    expect(result.summary, isNotEmpty);
    expect(result.keyPoints, isNotEmpty);
    expect(result.summary.length, lessThan(text.length));
  });

  test('chat replies respect response style', () {
    final concise = ai.replyTo('How should I start?', style: ResponseStyle.concise);
    final detailed = ai.replyTo('How should I start?', style: ResponseStyle.detailed);
    expect(concise, isNotEmpty);
    expect(detailed.length, greaterThan(concise.length));
  });
}
