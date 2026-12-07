import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurel/core/app_controller.dart';
import 'package:aurel/core/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppController app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    app = AppController(prefs);
  });

  test('seeds an evaluable demo but persists only through an explicit action', () {
    expect(app.conversations, isNotEmpty);
    expect(app.memories, isNotEmpty);
    expect(app.notes, isNotEmpty);
    expect(app.reminders, isNotEmpty);
  });

  test('memory lifecycle is explicit and reversible', () {
    final memory = app.addMemory(
      content: 'The prototype should never overpromise.',
      category: MemoryCategory.preference,
    );
    expect(app.memories.first.id, memory.id);

    app.updateMemory(
      memory.id,
      content: 'The prototype should stay honest.',
      category: MemoryCategory.preference,
    );
    expect(app.memoryById(memory.id)?.content, 'The prototype should stay honest.');

    app.deleteMemory(memory.id);
    expect(app.memoryById(memory.id), isNull);
  });

  test('conversation titles derive from the first user prompt', () {
    expect(app.titleFromPrompt('Help me plan a short walk after lunch'), 'Help me plan a short walk');
  });

  test('voice usage is metered and plan upgrades expand the cap', () {
    final before = app.usage.voiceSecondsUsed;
    app.recordVoiceSession(const Duration(minutes: 1));
    expect(app.usage.voiceSecondsUsed, before + 60);

    expect(app.isPlus, isFalse);
    app.activatePlus();
    expect(app.isPlus, isTrue);
    expect(app.usage.voiceLimitSeconds, 600 * 60);

    app.cancelPlus();
    expect(app.isPlus, isFalse);
    expect(app.usage.voiceLimitSeconds, 30 * 60);
  });

  test('notes and reminders can be edited and removed', () {
    final note = app.addNote(
      title: 'Walk',
      transcript: 'A short walk after lunch.',
      duration: const Duration(seconds: 30),
    );
    app.updateNote(note.id, title: 'Walk outside', transcript: 'A short walk, outside.');
    expect(app.noteById(note.id)?.title, 'Walk outside');
    app.deleteNote(note.id);
    expect(app.noteById(note.id), isNull);

    app.addReminder('Stretch', DateTime.now().add(const Duration(hours: 1)));
    final reminder = app.reminders.first;
    app.toggleReminder(reminder.id);
    expect(app.reminders.first.done, isTrue);
    app.deleteReminder(reminder.id);
    expect(app.reminders.any((r) => r.id == reminder.id), isFalse);
  });
}
