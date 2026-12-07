import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    // Seed WebRTC's audio device module with a voice-communication session
    // before the first room connects. LiveKit then prefers a connected
    // Bluetooth headset, keeps SCO/HFP active for the earbud mic and falls
    // back to the phone speaker when no headset is present.
    try {
      await lk.LiveKitClient.initialize(
        // ignore: experimental_member_use
        initialAudioSessionOptions: const lk.AudioSessionOptions.communication(),
      );
    } catch (error, stack) {
      // WebRTC also initializes lazily on first connect. Do not stop the app
      // from opening if an OEM rejects the pre-warm configuration.
      debugPrint('LiveKit audio pre-warm failed: $error\n$stack');
    }
  }
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppController(prefs),
      child: const AurelApp(),
    ),
  );
}
