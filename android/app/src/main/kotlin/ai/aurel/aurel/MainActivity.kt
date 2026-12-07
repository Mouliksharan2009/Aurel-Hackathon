package ai.aurel.aurel

import ai.aurel.aurel.vision.AurelVisionPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AurelAudioPlugin(this, flutterEngine.dartExecutor.binaryMessenger).register()
        AurelVisionPlugin(this, flutterEngine).register()
    }
}
