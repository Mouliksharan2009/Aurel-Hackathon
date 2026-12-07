package ai.aurel.aurel.vision

import android.app.Activity
import android.content.Context
import android.view.View
import androidx.camera.view.PreviewView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Registers the AUREL Eyes platform view and the on-device vision channel.
 * Keeping this native avoids copying camera frames across the Flutter bridge.
 */
class AurelVisionPlugin(
    private val activity: Activity,
    private val flutterEngine: FlutterEngine,
) {
    private val engine = VisionEngine(activity.applicationContext, activity)

    fun register() {
        engine.register(flutterEngine.dartExecutor.binaryMessenger)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            VIEW_TYPE,
            VisionPreviewFactory(engine),
        )
    }

    private class VisionPreviewFactory(
        private val engine: VisionEngine,
    ) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
            return VisionPlatformView(context, engine)
        }
    }

    private class VisionPlatformView(
        context: Context,
        private val engine: VisionEngine,
    ) : PlatformView {
        private val preview = PreviewView(context).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }

        init {
            engine.attachPreview(preview)
        }

        override fun getView(): View = preview

        override fun dispose() {
            engine.detachPreview()
        }
    }

    companion object {
        private const val VIEW_TYPE = "ai.aurel.vision/preview"
    }
}
