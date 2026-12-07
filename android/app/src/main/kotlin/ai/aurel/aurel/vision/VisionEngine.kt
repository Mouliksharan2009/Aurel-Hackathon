package ai.aurel.aurel.vision

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.RectF
import android.hardware.camera2.CameraCharacteristics
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import android.view.WindowManager
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.android.gms.tasks.Tasks
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.framework.image.MPImage
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.objectdetector.ObjectDetector
import com.google.mediapipe.tasks.vision.objectdetector.ObjectDetectorResult
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.atan
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Fully on-device AUREL Eyes engine. No frames, scene graphs or OCR text leave
 * this device. CameraX owns the camera in this build; ARCore precision depth is
 * intentionally not claimed because it cannot share the camera with CameraX.
 */
@OptIn(ExperimentalCamera2Interop::class)
internal class VisionEngine(
    private val context: Context,
    private val activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val TAG = "AurelVision"
        private const val METHOD_CHANNEL = "ai.aurel.vision/methods"
        private const val EVENT_CHANNEL = "ai.aurel.vision/events"
        private const val VIEW_TYPE = "ai.aurel.vision/preview"
        private const val MODEL_ASSET = "models/efficientdet_lite0.tflite"
        private const val ANALYSIS_WIDTH = 480
        private const val ANALYSIS_HEIGHT = 360
        private const val SCENE_INTERVAL_MS = 180L
        private const val MAX_SCENE_OBJECTS = 10
    }

    private val handler = Handler(Looper.getMainLooper())
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val cueExecutor = Executors.newSingleThreadExecutor()

    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private var eventSink: EventChannel.EventSink? = null

    @Volatile private var wantRunning = false
    @Volatile private var previewView: PreviewView? = null
    @Volatile private var cameraProvider: ProcessCameraProvider? = null
    @Volatile private var camera: Camera? = null
    @Volatile private var imageCapture: ImageCapture? = null
    @Volatile private var detector: ObjectDetector? = null
    @Volatile private var detectorBusy = false
    @Volatile private var detectorReady = false
    @Volatile private var cameraReady = false
    @Volatile private var torchOn = false
    // Blind mode always lights the scene as soon as the camera reports low
    // light. There is no spoken low-light prompt and no user setting to find.
    @Volatile private var autoTorch = true
    @Volatile private var lightLevel = "unknown"
    @Volatile private var fps = 0.0
    @Volatile private var analysisWidth = ANALYSIS_WIDTH
    @Volatile private var analysisHeight = ANALYSIS_HEIGHT
    @Volatile private var focalPx = 500f
    @Volatile private var sensorWidthMm = 5.6f
    @Volatile private var focalMm = 4.7f

    private var framesThisSecond = 0
    private var lastFpsAt = 0L
    private var lastSceneAt = 0L
    private var nextTrackId = 1
    private var torchAutoActivated = false

    private val tracks = mutableListOf<Track>()
    private val pendingBitmaps = ConcurrentHashMap<Long, Bitmap>()
    private val pendingMeta = ConcurrentHashMap<Long, FrameMeta>()
    @Volatile private var lastSceneEvent: HashMap<String, Any?>? = null

    private var tts: TextToSpeech? = null
    @Volatile private var ttsReady = false
    @Volatile private var ttsLanguage = "en-IN"
    @Volatile private var speechRate = 0.95f
    private var pendingSpeech: String? = null

    private var speechRecognizer: SpeechRecognizer? = null
    @Volatile private var sttLanguage = "en-IN"
    @Volatile private var listening = false
    @Volatile private var sttMode = "off"
    @Volatile private var sttGeneration = 0
    @Volatile private var maxRms = -2f

    private val latinRecognizer by lazy {
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }
    private val devanagariRecognizer by lazy {
        TextRecognition.getClient(DevanagariTextRecognizerOptions.Builder().build())
    }
    private val barcodeScanner by lazy {
        BarcodeScanning.getClient()
    }

    init {
        initTts()
    }

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
        eventChannel = EventChannel(messenger, EVENT_CHANNEL)
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    fun attachPreview(view: PreviewView) {
        previewView = view
        if (wantRunning) startCameraIfPossible()
    }

    fun detachPreview() {
        previewView = null
        stopCamera()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> result.success(start())
            "stop" -> {
                wantRunning = false
                stopCamera()
                stopSpeaking()
                stopListening()
                result.success(true)
            }
            "setTorch" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                result.success(setTorch(enabled))
            }
            "toggleTorch" -> result.success(setTorch(!torchOn))
            "setAutoTorch" -> {
                // Kept for older clients. Blind mode always enables the torch
                // automatically when the scene is dark.
                autoTorch = true
                if (lightLevel == "low" && !torchOn && !torchAutoActivated) {
                    torchAutoActivated = true
                    handler.post { setTorch(true) }
                }
                result.success(true)
            }
            "readText" -> readText(result)
            "scanBarcode" -> scanBarcode(result)
            "speak" -> {
                val text = call.argument<String>("text").orEmpty()
                val flush = call.argument<Boolean>("flush") ?: true
                speak(text, flush)
                result.success(true)
            }
            "stopSpeaking" -> {
                stopSpeaking()
                result.success(true)
            }
            "setSpeechRate" -> {
                speechRate = (call.argument<Double>("rate") ?: 0.95).toFloat().coerceIn(0.55f, 1.35f)
                tts?.setSpeechRate(speechRate)
                result.success(true)
            }
            "setLanguage" -> {
                val language = call.argument<String>("language") ?: "en-IN"
                setLanguage(language)
                result.success(true)
            }
            "playDirectionCue" -> {
                val pan = (call.argument<Double>("pan") ?: 0.0).toFloat().coerceIn(-1f, 1f)
                val proximity = (call.argument<Double>("proximity") ?: 0.5).toFloat().coerceIn(0f, 1f)
                playDirectionCue(pan, proximity)
                result.success(true)
            }
            "haptic" -> {
                val proximity = (call.argument<Double>("proximity") ?: 0.5).toFloat().coerceIn(0f, 1f)
                playHaptic(proximity)
                result.success(true)
            }
            "startListening" -> startListening(call, result)
            "finishListening" -> {
                finishListening()
                result.success(true)
            }
            "stopListening" -> {
                stopListening()
                result.success(true)
            }
            "getStatus" -> result.success(statusMap())
            "getScene" -> result.success(lastSceneEvent ?: statusMap())
            "getCapabilities" -> result.success(capabilitiesMap())
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        emit(statusMap())
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    // ---------------------------------------------------------------------
    // Camera
    // ---------------------------------------------------------------------

    private fun start(): Boolean {
        wantRunning = true
        startCameraIfPossible()
        return true
    }

    private fun hasCameraPermission(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED

    private fun startCameraIfPossible() {
        val view = previewView ?: return
        if (!wantRunning) return
        if (cameraReady || cameraProvider != null) return
        if (!hasCameraPermission()) {
            emitStatus("permission_required", "Camera permission is required for AUREL Eyes.")
            return
        }

        emitStatus("starting", "Starting camera and on-device detector.")
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            try {
                val provider = future.get()
                cameraProvider = provider
                ensureDetector {
                    bindCamera(provider, view)
                }
            } catch (error: Exception) {
                Log.e(TAG, "Camera provider failed", error)
                cameraProvider = null
                emitStatus("error", "Camera failed to start: ${error.message}")
            }
        }, ContextCompat.getMainExecutor(context))
    }

    private fun ensureDetector(onReady: () -> Unit) {
        if (detectorReady) {
            onReady()
            return
        }
        analysisExecutor.execute {
            if (!detectorReady) {
                try {
                    // CPU is intentionally the default. The GPU delegate can
                    // stall on some Mali/Adreno drivers during first inference,
                    // which would leave the camera running with no detections.
                    detector = createDetector(Delegate.CPU)
                    detectorReady = true
                    Log.i(TAG, "Object detector ready (CPU)")
                } catch (cpuError: Exception) {
                    Log.e(TAG, "CPU detector failed, trying GPU", cpuError)
                    try {
                        detector = createDetector(Delegate.GPU)
                        detectorReady = true
                        Log.i(TAG, "Object detector ready (GPU fallback)")
                    } catch (gpuError: Exception) {
                        Log.e(TAG, "Detector failed", gpuError)
                        handler.post {
                            emitStatus("error", "On-device detector failed: ${gpuError.message}")
                        }
                        return@execute
                    }
                }
            }
            handler.post {
                if (detectorReady) onReady()
            }
        }
    }

    private fun createDetector(delegate: Delegate): ObjectDetector {
        val baseOptions = BaseOptions.builder()
            .setModelAssetPath(MODEL_ASSET)
            .setDelegate(delegate)
            .build()
        val options = ObjectDetector.ObjectDetectorOptions.builder()
            .setBaseOptions(baseOptions)
            .setRunningMode(RunningMode.LIVE_STREAM)
            .setScoreThreshold(0.38f)
            .setMaxResults(15)
            .setResultListener { result, input ->
                onDetectionResult(result, input)
            }
            .setErrorListener { error ->
                Log.e(TAG, "Detector error", error)
                detectorBusy = false
                emitStatus("error", "Detector error: ${error.message}")
            }
            .build()
        return ObjectDetector.createFromOptions(context, options)
    }

    private fun bindCamera(provider: ProcessCameraProvider, view: PreviewView) {
        try {
            provider.unbindAll()
            val lifecycleOwner = activity as? LifecycleOwner
            if (lifecycleOwner == null) {
                emitStatus("error", "Camera lifecycle is unavailable.")
                return
            }

            val preview = Preview.Builder()
                .setTargetAspectRatio(androidx.camera.core.AspectRatio.RATIO_4_3)
                .build()
            preview.setSurfaceProvider(view.surfaceProvider)

            val resolutionSelector = ResolutionSelector.Builder()
                .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                .setResolutionStrategy(
                    ResolutionStrategy(
                        android.util.Size(ANALYSIS_WIDTH, ANALYSIS_HEIGHT),
                        ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                    ),
                )
                .build()
            val analysis = ImageAnalysis.Builder()
                .setResolutionSelector(resolutionSelector)
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                .build()
            analysis.setAnalyzer(analysisExecutor) { image ->
                analyzeFrame(image)
            }

            val capture = ImageCapture.Builder()
                .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                .setTargetRotation(view.display.rotation)
                .build()
            imageCapture = capture

            val boundCamera = provider.bindToLifecycle(
                lifecycleOwner,
                CameraSelector.DEFAULT_BACK_CAMERA,
                preview,
                analysis,
                capture,
            )
            camera = boundCamera
            cameraReady = true
            readCameraIntrinsics(boundCamera)
            updateTorchState(boundCamera.cameraInfo.hasFlashUnit() && torchOn)
            keepScreenOn(true)
            emitStatus("running", "AUREL Eyes is running on-device.")
        } catch (error: Exception) {
            Log.e(TAG, "Camera bind failed", error)
            cameraReady = false
            cameraProvider = null
            emitStatus("error", "Camera could not be bound: ${error.message}")
        }
    }

    private fun readCameraIntrinsics(camera: Camera) {
        try {
            val info = Camera2CameraInfo.from(camera.cameraInfo)
            val focal = info.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
                ?.firstOrNull()
            val sensor = info.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
            if (focal != null && focal > 0f) focalMm = focal
            if (sensor != null && sensor.width > 0f) sensorWidthMm = sensor.width
            focalPx = focalMm * ANALYSIS_WIDTH / max(0.1f, sensorWidthMm)
            Log.i(TAG, "Intrinsics focal=${focalMm}mm sensor=${sensorWidthMm}mm focalPx=$focalPx")
        } catch (error: Exception) {
            Log.w(TAG, "Could not read camera intrinsics; using defaults", error)
        }
    }

    private fun stopCamera() {
        try {
            cameraProvider?.unbindAll()
        } catch (_: Exception) {
        }
        camera = null
        imageCapture = null
        cameraReady = false
        cameraProvider = null
        detectorBusy = false
        torchOn = false
        torchAutoActivated = false
        lastSceneEvent = null
        keepScreenOn(false)
        clearTracks()
        pendingBitmaps.values.forEach { it.recycle() }
        pendingBitmaps.clear()
        pendingMeta.clear()
        if (wantRunning) {
            emitStatus("stopped", "Camera stopped.")
        }
    }

    private fun keepScreenOn(on: Boolean) {
        handler.post {
            if (on) {
                activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    // ---------------------------------------------------------------------
    // Frame analysis
    // ---------------------------------------------------------------------

    private fun analyzeFrame(image: ImageProxy) {
        if (!cameraReady || detector == null) {
            image.close()
            return
        }
        if (detectorBusy) {
            image.close()
            return
        }
        detectorBusy = true
        val sourceWidth = image.width
        try {
            val original = image.toBitmap()
            val rotated = rotateBitmap(original, image.imageInfo.rotationDegrees)
            if (rotated !== original) original.recycle()
            analysisWidth = rotated.width
            analysisHeight = rotated.height
            focalPx = focalMm * sourceWidth / max(0.1f, sensorWidthMm)

            framesThisSecond += 1
            val now = SystemClock.uptimeMillis()
            if (lastFpsAt == 0L) lastFpsAt = now
            if (now - lastFpsAt >= 1000L) {
                fps = framesThisSecond * 1000.0 / (now - lastFpsAt).coerceAtLeast(1L)
                framesThisSecond = 0
                lastFpsAt = now
            }

            updateLight(rotated)
            val timestamp = SystemClock.uptimeMillis()
            pendingBitmaps[timestamp] = rotated
            pendingMeta[timestamp] = FrameMeta(rotated.width, rotated.height)

            val mpImage = BitmapImageBuilder(rotated).build()
            try {
                detector?.detectAsync(mpImage, timestamp)
            } catch (error: Exception) {
                mpImage.close()
                throw error
            }

        } catch (error: Exception) {
            detectorBusy = false
            Log.e(TAG, "Frame analysis failed", error)
            emitStatus("error", "Frame analysis failed: ${error.message}")
        } finally {
            image.close()
        }
    }

    private fun rotateBitmap(bitmap: Bitmap, degrees: Int): Bitmap {
        if (degrees % 360 == 0) return bitmap
        val matrix = Matrix()
        matrix.postRotate(degrees.toFloat())
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    private fun updateLight(bitmap: Bitmap) {
        var sum = 0L
        var count = 0
        val stepX = max(1, bitmap.width / 24)
        val stepY = max(1, bitmap.height / 24)
        var y = 0
        while (y < bitmap.height) {
            var x = 0
            while (x < bitmap.width) {
                val color = bitmap.getPixel(x, y)
                val luma = ((color shr 16 and 0xff) * 299 +
                    (color shr 8 and 0xff) * 587 +
                    (color and 0xff) * 114) / 1000
                sum += luma
                count++
                x += stepX
            }
            y += stepY
        }
        val average = if (count == 0) 999 else (sum / count).toInt()
        val level = when {
            average < 55 -> "low"
            average < 100 -> "dim"
            else -> "ok"
        }
        if (level != lightLevel) {
            lightLevel = level
            if (level == "low") {
                // Auto-torch is one-way for this camera session. Repeatedly
                // turning it off/on as exposure fluctuates is distracting and
                // can look like a flashing glitch. No spoken alert: light is
                // not something the listener should have to manage.
                if (autoTorch && !torchOn && !torchAutoActivated) {
                    torchAutoActivated = true
                    handler.post { setTorch(true) }
                }
            }
            emit(statusMap())
        }
    }

    private fun onDetectionResult(result: ObjectDetectorResult, input: MPImage) {
        val timestamp = result.timestampMs()
        val meta = pendingMeta.remove(timestamp)
        val width = meta?.width ?: analysisWidth
        val height = meta?.height ?: analysisHeight
        try {
            val raw = ArrayList<RawDetection>()
            for (detection in result.detections()) {
                val category = detection.categories().firstOrNull() ?: continue
                val label = category.categoryName().ifBlank {
                    COCO_LABELS.getOrNull(category.index()) ?: "object"
                }.lowercase(Locale.US)
                val box = detection.boundingBox()
                if (box.width() <= 1f || box.height() <= 1f) continue
                raw.add(RawDetection(label, category.score(), RectF(box)))
            }
            updateTracks(raw, width, height)
            val now = SystemClock.uptimeMillis()
            if (now - lastSceneAt >= SCENE_INTERVAL_MS) {
                lastSceneAt = now
                emitScene(now)
            }
        } catch (error: Exception) {
            Log.e(TAG, "Detection result failed", error)
        } finally {
            detectorBusy = false
            pendingBitmaps.remove(timestamp)?.let { if (!it.isRecycled) it.recycle() }
            try {
                input.close()
            } catch (_: Exception) {
            }
        }
    }

    // ---------------------------------------------------------------------
    // Tracking and scene graph
    // ---------------------------------------------------------------------

    private class Track(
        var id: Int,
        var label: String,
        var box: RectF,
        var score: Float,
        var distance: Float,
        var bearing: Float,
        var distanceConfidence: String,
        var firstSeen: Long,
        var lastSeen: Long,
        var hits: Int,
    )

    private data class FrameMeta(val width: Int, val height: Int)

    private fun updateTracks(raw: List<RawDetection>, width: Int, height: Int) {
        val now = SystemClock.uptimeMillis()
        val matched = HashSet<Int>()
        for (detection in raw) {
            val prior = SIZE_PRIORS[detection.label] ?: SizePrior(0.55f, 0.55f)
            val (distance, distanceConfidence) = VisionGeometry.distanceMeters(
                prior,
                detection.box,
                focalPx,
                height,
            )
            val centerXNorm = ((detection.box.left + detection.box.right) / 2f) / width
            val bearing = VisionGeometry.bearingDegrees(centerXNorm, width, focalPx)
            val normalized = RectF(
                detection.box.left / width,
                detection.box.top / height,
                detection.box.right / width,
                detection.box.bottom / height,
            )

            var bestSameLabel: Track? = null
            var bestSameScore = 0f
            var bestAny: Track? = null
            var bestAnyScore = 0f
            for (track in tracks) {
                if (track.id in matched) continue
                val overlap = VisionGeometry.iou(track.box, normalized)
                if (track.label == detection.label && overlap > bestSameScore) {
                    bestSameScore = overlap
                    bestSameLabel = track
                }
                if (overlap > bestAnyScore) {
                    bestAnyScore = overlap
                    bestAny = track
                }
            }
            val best = if (bestSameLabel != null && bestSameScore >= 0.20f) {
                bestSameLabel
            } else if (bestAny != null && bestAnyScore >= 0.48f) {
                bestAny
            } else {
                null
            }
            if (best != null) {
                matched.add(best.id)
                best.box = blendRect(best.box, normalized, 0.28f)
                best.score = best.score * 0.72f + detection.score * 0.28f
                best.distance = best.distance * 0.68f + distance * 0.32f
                best.bearing = best.bearing * 0.68f + bearing * 0.32f
                best.distanceConfidence = distanceConfidence
                // Keep the label stable unless the new class is clearly
                // stronger. This prevents cat/dog or chair/sofa flapping.
                if (best.label != detection.label && detection.score > best.score + 0.12f) {
                    best.label = detection.label
                }
                best.lastSeen = now
                best.hits += 1
            } else {
                val track = Track(
                    nextTrackId++,
                    detection.label,
                    normalized,
                    detection.score,
                    distance,
                    bearing,
                    distanceConfidence,
                    now,
                    now,
                    1,
                )
                tracks.add(track)
                matched.add(track.id)
            }
        }
        tracks.removeAll { now - it.lastSeen > 2200L }
    }

    private fun blendRect(old: RectF, new: RectF, weightNew: Float): RectF {
        val wOld = 1f - weightNew
        return RectF(
            old.left * wOld + new.left * weightNew,
            old.top * wOld + new.top * weightNew,
            old.right * wOld + new.right * weightNew,
            old.bottom * wOld + new.bottom * weightNew,
        )
    }

    private fun emitScene(now: Long) {
        val objects = ArrayList<HashMap<String, Any?>>()
        val sorted = tracks
            .filter { it.hits >= 1 && now - it.lastSeen <= 1800L }
            .sortedWith(
                compareByDescending<Track> {
                    val center = 1f - min(1f, kotlin.math.abs(it.box.centerX() - 0.5f) * 2f)
                    val near = 1f - min(1f, it.distance / 8f)
                    it.score * 0.55f + center * 0.25f + near * 0.20f
                }.thenBy { it.distance }
            )
            .take(MAX_SCENE_OBJECTS)

        for (track in sorted) {
            val distanceRange = VisionGeometry.distanceRange(track.distance, track.distanceConfidence)
            val item = HashMap<String, Any?>()
            item["id"] = track.id
            item["label"] = track.label
            item["score"] = track.score.toDouble()
            item["left"] = track.box.left.toDouble()
            item["top"] = track.box.top.toDouble()
            item["right"] = track.box.right.toDouble()
            item["bottom"] = track.box.bottom.toDouble()
            item["bearing_deg"] = track.bearing.toDouble()
            item["distance_m"] = track.distance.toDouble()
            item["distance_range"] = distanceRange
            item["distance_confidence"] = track.distanceConfidence
            item["zone"] = VisionGeometry.zoneFor(track.bearing)
            item["height_zone"] = VisionGeometry.heightZoneFor(track.box.centerY())
            item["stable_ms"] = (now - track.firstSeen).toLong()
            item["hits"] = track.hits
            objects.add(item)
        }

        val event = statusMap()
        event["type"] = "scene"
        event["timestamp_ms"] = System.currentTimeMillis()
        event["width"] = analysisWidth
        event["height"] = analysisHeight
        event["objects"] = objects
        lastSceneEvent = event
        emit(event)
    }

    private fun clearTracks() {
        tracks.clear()
        nextTrackId = 1
    }

    // ---------------------------------------------------------------------
    // Torch
    // ---------------------------------------------------------------------

    private fun setTorch(enabled: Boolean): Boolean {
        val boundCamera = camera ?: return false
        if (!boundCamera.cameraInfo.hasFlashUnit()) return false
        return try {
            boundCamera.cameraControl.enableTorch(enabled)
            torchOn = enabled
            emit(statusMap())
            true
        } catch (error: Exception) {
            Log.e(TAG, "Torch failed", error)
            false
        }
    }

    private fun updateTorchState(enabled: Boolean) {
        torchOn = enabled
    }

    // ---------------------------------------------------------------------
    // OCR and barcode
    // ---------------------------------------------------------------------

    private fun captureStill(
        onSaved: (File) -> Unit,
        onError: (String) -> Unit,
    ) {
        val capture = imageCapture
        if (capture == null || !cameraReady) {
            onError("Camera is not ready.")
            return
        }
        val file = File(context.cacheDir, "aurel_capture_${System.currentTimeMillis()}.jpg")
        val options = ImageCapture.OutputFileOptions.Builder(file).build()
        capture.takePicture(
            options,
            ContextCompat.getMainExecutor(context),
            object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(outputFileResults: ImageCapture.OutputFileResults) {
                    onSaved(file)
                }

                override fun onError(exception: ImageCaptureException) {
                    file.delete()
                    onError(exception.message ?: "Could not capture an image.")
                }
            },
        )
    }

    private fun readText(result: MethodChannel.Result) {
        captureStill(
            onSaved = { file ->
                analysisExecutor.execute {
                    try {
                        val payload = runOcr(file)
                        handler.post {
                            file.delete()
                            emit(mapOf("type" to "ocr") + payload)
                            result.success(payload)
                        }
                    } catch (error: Exception) {
                        file.delete()
                        handler.post {
                            result.error("ocr_failed", error.message, null)
                        }
                    }
                }
            },
            onError = { message -> result.error("capture_failed", message, null) },
        )
    }

    private fun runOcr(file: File): Map<String, Any?> {
        val image = InputImage.fromFilePath(context, android.net.Uri.fromFile(file))
        val latinText = runCatching {
            Tasks.await(latinRecognizer.process(image), 10, TimeUnit.SECONDS).text.trim()
        }.getOrDefault("")
        val devanagariText = runCatching {
            Tasks.await(devanagariRecognizer.process(image), 10, TimeUnit.SECONDS).text.trim()
        }.getOrDefault("")
        val chosen = if (devanagariText.length > latinText.length + 3) devanagariText else {
            latinText.ifBlank { devanagariText }
        }
        val hasDevanagari = chosen.any { it.code in 0x0900..0x097F }
        val lines = chosen.lines().map { it.trim() }.filter { it.isNotEmpty() }
        val payload = HashMap<String, Any?>()
        payload["text"] = chosen
        payload["lines"] = lines
        payload["language"] = if (hasDevanagari) "hi" else "en"
        payload["characters"] = chosen.length
        return payload
    }

    private fun scanBarcode(result: MethodChannel.Result) {
        captureStill(
            onSaved = { file ->
                analysisExecutor.execute {
                    try {
                        val image = InputImage.fromFilePath(context, android.net.Uri.fromFile(file))
                        val barcodes = Tasks.await(barcodeScanner.process(image), 10, TimeUnit.SECONDS)
                        val values = barcodes.mapNotNull { it.rawValue }.filter { it.isNotBlank() }
                        val formats = barcodes.mapNotNull {
                            when (it.format) {
                                Barcode.FORMAT_QR_CODE -> "QR"
                                Barcode.FORMAT_EAN_13 -> "EAN-13"
                                Barcode.FORMAT_EAN_8 -> "EAN-8"
                                Barcode.FORMAT_UPC_A -> "UPC-A"
                                Barcode.FORMAT_CODE_128 -> "CODE-128"
                                Barcode.FORMAT_CODE_39 -> "CODE-39"
                                else -> "barcode"
                            }
                        }.distinct()
                        val payload = HashMap<String, Any?>()
                        payload["type"] = "barcode"
                        payload["values"] = values
                        payload["formats"] = formats
                        payload["text"] = values.joinToString("; ")
                        handler.post {
                            file.delete()
                            emit(payload)
                            result.success(payload)
                        }
                    } catch (error: Exception) {
                        file.delete()
                        handler.post { result.error("barcode_failed", error.message, null) }
                    }
                }
            },
            onError = { message -> result.error("capture_failed", message, null) },
        )
    }

    // ---------------------------------------------------------------------
    // TTS
    // ---------------------------------------------------------------------

    private fun initTts() {
        tts = TextToSpeech(context) { status ->
            if (status == TextToSpeech.SUCCESS) {
                val locale = Locale.forLanguageTag(ttsLanguage)
                val languageResult = tts?.setLanguage(locale)
                if (languageResult == TextToSpeech.LANG_MISSING_DATA ||
                    languageResult == TextToSpeech.LANG_NOT_SUPPORTED
                ) {
                    tts?.language = Locale.US
                    ttsLanguage = "en-US"
                }
                tts?.setSpeechRate(speechRate)
                ttsReady = true
                pendingSpeech?.let {
                    pendingSpeech = null
                    speak(it, true)
                }
                emit(statusMap())
            } else {
                emitStatus("tts_error", "On-device speech is unavailable.")
            }
        }
        tts?.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build(),
        )
        tts?.setOnUtteranceProgressListener(
            object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) {
                    emit(mapOf("type" to "tts_done"))
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    emit(mapOf("type" to "tts_error"))
                }
            },
        )
    }

    private fun speak(text: String, flush: Boolean) {
        if (text.isBlank()) return
        // Native TTS is only a fallback for Sarvam speech. Never let the mic
        // session keep running while the phone speaker is talking.
        stopListening()
        val engine = tts
        if (!ttsReady || engine == null) {
            pendingSpeech = text
            return
        }
        val mode = if (flush) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
        engine.speak(text, mode, null, "aurel-${SystemClock.uptimeMillis()}")
    }

    private fun stopSpeaking() {
        pendingSpeech = null
        tts?.stop()
    }

    private fun setLanguage(language: String) {
        ttsLanguage = language
        sttLanguage = language
        val locale = Locale.forLanguageTag(language)
        val languageResult = tts?.setLanguage(locale)
        if (languageResult == TextToSpeech.LANG_MISSING_DATA ||
            languageResult == TextToSpeech.LANG_NOT_SUPPORTED
        ) {
            tts?.language = Locale.US
            ttsLanguage = "en-US"
        }
        sttGeneration += 1
        sttMode = "off"
        listening = false
        speechRecognizer?.destroy()
        speechRecognizer = null
    }

    // ---------------------------------------------------------------------
    // Speech recognition
    // ---------------------------------------------------------------------

    private fun startListening(call: MethodCall, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("permission_required", "Microphone permission is required.", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            result.error("stt_unavailable", "Speech recognition is not available on this device.", null)
            return
        }
        // Hold-to-talk has exactly one recognition mode. The controller
        // starts a session on press and finalizes it on release.
        val mode = "command"
        handler.post {
            try {
                if (speechRecognizer == null) {
                    speechRecognizer = SpeechRecognizer.createSpeechRecognizer(context)
                }
                if (listening) {
                    // A stale session must not leave the new one returning
                    // ERROR_RECOGNIZER_BUSY on slower devices. Bump the
                    // generation first so its late callbacks are ignored.
                    sttGeneration += 1
                    try {
                        speechRecognizer?.cancel()
                    } catch (_: Exception) {
                    }
                    listening = false
                }
                val generation = ++sttGeneration
                val intent = android.content.Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, sttLanguage)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    // Android's speech service is the only system-provided
                    // recognizer. Do not force an offline model that many
                    // devices do not ship; it would make voice control unusable.
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                    // Keep the session open while the finger is down. The
                    // controller stops listening on release, so a pause in the
                    // middle of a sentence must not submit a partial question.
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 60000)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 60000)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 300)
                }
                sttMode = mode
                maxRms = -2f
                listening = true
                speechRecognizer?.setRecognitionListener(recognitionListener(generation))
                speechRecognizer?.startListening(intent)
                Log.i(TAG, "STT start mode=$mode language=$sttLanguage")
                emit(listeningEvent(true, mode))
                result.success(true)
            } catch (error: Exception) {
                listening = false
                sttMode = "off"
                result.error("stt_failed", error.message, null)
            }
        }
    }

    private fun finishListening() {
        handler.post {
            try {
                // stopListening() (not cancel) produces onResults with the
                // best transcript while keeping the current mode alive.
                speechRecognizer?.stopListening()
            } catch (_: Exception) {
            }
        }
    }

    private fun stopListening() {
        val mode = sttMode
        sttMode = "off"
        listening = false
        sttGeneration += 1
        handler.post {
            try {
                speechRecognizer?.cancel()
            } catch (_: Exception) {
            }
            if (mode != "off") emit(listeningEvent(false, mode))
        }
    }

    private fun listeningEvent(active: Boolean, mode: String): Map<String, Any?> =
        mapOf(
            "type" to "listening",
            "active" to active,
            "mode" to mode,
        )

    private fun recognitionListener(generation: Int): RecognitionListener =
        object : RecognitionListener {
        override fun onReadyForSpeech(params: android.os.Bundle?) {
            if (generation != sttGeneration || sttMode == "off") return
            emit(listeningEvent(true, sttMode))
        }

        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {
            if (generation == sttGeneration && rmsdB > maxRms) maxRms = rmsdB
        }
        override fun onBufferReceived(buffer: ByteArray?) {}

        override fun onEndOfSpeech() {
            // Wait for onResults/onError. The controller owns the visual state
            // until the transcript or an error actually arrives.
        }

        override fun onError(error: Int) {
            if (generation != sttGeneration) return
            val mode = sttMode
            sttMode = "off"
            listening = false
            if (mode == "off") return
            Log.w(TAG, "STT error mode=$mode code=$error maxRms=$maxRms ${speechErrorMessage(error)}")
            if (error == SpeechRecognizer.ERROR_CLIENT ||
                error == SpeechRecognizer.ERROR_AUDIO ||
                error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY ||
                error == SpeechRecognizer.ERROR_SERVER
            ) {
                // Recreate the recognizer after a broken session. Reusing a
                // wedged SpeechRecognizer is a common cause of permanent
                // "no match" loops on Android.
                try {
                    speechRecognizer?.destroy()
                } catch (_: Exception) {
                }
                speechRecognizer = null
            }
            emit(
                mapOf(
                    "type" to "speech_error",
                    "code" to error,
                    "mode" to mode,
                    "message" to speechErrorMessage(error),
                ),
            )
            if (mode != "off") emit(listeningEvent(false, mode))
        }

        override fun onResults(results: android.os.Bundle?) {
            if (generation != sttGeneration) return
            val mode = sttMode
            sttMode = "off"
            listening = false
            if (mode == "off") return
            val alternatives = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.map { it.trim() }
                ?.filter { it.isNotEmpty() }
                .orEmpty()
            val text = alternatives.firstOrNull().orEmpty()
            Log.i(TAG, "STT result mode=$mode chars=${text.length} alternatives=${alternatives.size} maxRms=$maxRms")
            if (text.isNotBlank()) {
                val confidences = results
                    ?.getFloatArray(SpeechRecognizer.CONFIDENCE_SCORES)
                    ?.map { it.toDouble() }
                    .orEmpty()
                emit(
                    mapOf(
                        "type" to "transcript",
                        "text" to text,
                        "alternatives" to alternatives,
                        "confidences" to confidences,
                        "final" to true,
                        "mode" to mode,
                    ),
                )
            } else {
                emit(
                    mapOf(
                        "type" to "speech_error",
                        "code" to SpeechRecognizer.ERROR_NO_MATCH,
                        "mode" to mode,
                        "message" to speechErrorMessage(SpeechRecognizer.ERROR_NO_MATCH),
                    ),
                )
            }
            if (mode != "off") emit(listeningEvent(false, mode))
        }

        override fun onPartialResults(partialResults: android.os.Bundle?) {
            if (generation != sttGeneration || sttMode == "off") return
            val text = partialResults
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()
                .orEmpty()
            if (text.isNotBlank()) {
                Log.d(TAG, "STT partial mode=$sttMode chars=${text.length} maxRms=$maxRms")
                emit(
                    mapOf(
                        "type" to "transcript",
                        "text" to text,
                        "final" to false,
                        "mode" to sttMode,
                    ),
                )
            }
        }

        override fun onEvent(eventType: Int, params: android.os.Bundle?) {}
    }

    private fun speechErrorMessage(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error."
        SpeechRecognizer.ERROR_CLIENT -> "Speech client error."
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission is missing."
        SpeechRecognizer.ERROR_NETWORK -> "Speech recognition needs a network connection."
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Speech recognition timed out."
        SpeechRecognizer.ERROR_NO_MATCH -> "I didn't catch that. Try again."
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Speech recognition is busy."
        SpeechRecognizer.ERROR_SERVER -> "Speech server error."
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "I didn't hear anything."
        else -> "Speech recognition error $error."
    }

    // ---------------------------------------------------------------------
    // Spatial cues and haptics
    // ---------------------------------------------------------------------

    private fun playDirectionCue(pan: Float, proximity: Float) {
        cueExecutor.execute {
            try {
                val sampleRate = 44100
                val durationMs = 110
                val samples = sampleRate * durationMs / 1000
                val buffer = ShortArray(samples * 2)
                val frequency = 720.0 + proximity.coerceIn(0f, 1f) * 520.0
                val leftGain = if (pan <= 0f) 1f else 1f - pan
                val rightGain = if (pan >= 0f) 1f else 1f + pan
                val amplitude = (Short.MAX_VALUE * (0.18 + proximity * 0.18)).toInt()
                for (i in 0 until samples) {
                    val envelope = when {
                        i < 80 -> i / 80.0
                        i > samples - 240 -> (samples - i) / 240.0
                        else -> 1.0
                    }
                    val value = (sin(2.0 * PI * frequency * i / sampleRate) * amplitude * envelope).toInt()
                    buffer[i * 2] = (value * leftGain).toInt().toShort()
                    buffer[i * 2 + 1] = (value * rightGain).toInt().toShort()
                }
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                            .build(),
                    )
                    .setBufferSizeInBytes(buffer.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(buffer, 0, buffer.size)
                track.play()
                Thread.sleep((durationMs + 50).toLong())
                track.stop()
                track.release()
            } catch (error: Exception) {
                Log.w(TAG, "Direction cue failed", error)
            }
        }
    }

    private fun playHaptic(proximity: Float) {
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager)
                    .defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (!vibrator.hasVibrator()) return
            val duration = (35 + proximity.coerceIn(0f, 1f) * 90).toLong()
            val amplitude = (80 + proximity.coerceIn(0f, 1f) * 175).toInt()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createOneShot(duration, amplitude))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(duration)
            }
        } catch (error: Exception) {
            Log.w(TAG, "Haptic failed", error)
        }
    }

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    private fun statusMap(): HashMap<String, Any?> {
        val map = HashMap<String, Any?>()
        map["status"] = when {
            !wantRunning -> "idle"
            !hasCameraPermission() -> "permission_required"
            cameraReady -> "running"
            else -> "starting"
        }
        map["camera_ready"] = cameraReady
        map["detector_ready"] = detectorReady
        map["torch"] = torchOn
        map["light"] = lightLevel
        map["fps"] = fps
        map["width"] = analysisWidth
        map["height"] = analysisHeight
        map["focal_px"] = focalPx
        map["tts_ready"] = ttsReady
        map["tts_language"] = ttsLanguage
        map["listening"] = listening
        map["listen_mode"] = sttMode
        map["auto_torch"] = autoTorch
        return map
    }

    private fun capabilitiesMap(): HashMap<String, Any?> {
        val map = HashMap<String, Any?>()
        map["camera"] = context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
        map["speech_recognition"] = SpeechRecognizer.isRecognitionAvailable(context)
        map["tts"] = ttsReady
        map["torch"] = camera?.cameraInfo?.hasFlashUnit() == true
        map["model"] = "efficientdet_lite0_int8"
        map["local_only"] = true
        return map
    }

    private fun emitStatus(status: String, message: String? = null) {
        val event = statusMap()
        event["type"] = "status"
        event["status"] = status
        if (message != null) event["message"] = message
        emit(event)
    }

    private fun emit(event: Map<String, Any?>) {
        handler.post {
            try {
                eventSink?.success(event)
            } catch (error: Exception) {
                Log.w(TAG, "Event emit failed", error)
            }
        }
    }
}
