package ai.aurel.aurel.vision

import android.graphics.RectF
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.max
import kotlin.math.min

/**
 * The on-device object detector uses the standard COCO 80-class model.
 * Keep this list aligned with the model metadata. Custom semantic classes
 * (door, stairs, curb, etc.) need a separately trained detector; they are not
 * pretended into existence here.
 */
internal val COCO_LABELS = listOf(
    "person", "bicycle", "car", "motorcycle", "airplane", "bus", "train", "truck", "boat",
    "traffic light", "fire hydrant", "stop sign", "parking meter", "bench", "bird", "cat",
    "dog", "horse", "sheep", "cow", "elephant", "bear", "zebra", "giraffe", "backpack",
    "umbrella", "handbag", "tie", "suitcase", "frisbee", "skis", "snowboard", "sports ball",
    "kite", "baseball bat", "baseball glove", "skateboard", "surfboard", "tennis racket",
    "bottle", "wine glass", "cup", "fork", "knife", "spoon", "bowl", "banana", "apple",
    "sandwich", "orange", "broccoli", "carrot", "hot dog", "pizza", "donut", "cake", "chair",
    "couch", "potted plant", "bed", "dining table", "toilet", "tv", "laptop", "mouse",
    "remote", "keyboard", "cell phone", "microwave", "oven", "toaster", "sink",
    "refrigerator", "book", "clock", "vase", "scissors", "teddy bear", "hair drier",
    "toothbrush",
)

/**
 * Real-world size priors in metres. These are deliberately conservative; the
 * distance is always presented as an estimate, never as a measurement.
 */
internal data class SizePrior(val heightM: Float, val widthM: Float)

internal val SIZE_PRIORS: Map<String, SizePrior> = mapOf(
    "person" to SizePrior(1.70f, 0.52f),
    "bicycle" to SizePrior(1.05f, 1.70f),
    "car" to SizePrior(1.50f, 4.30f),
    "motorcycle" to SizePrior(1.10f, 2.00f),
    "bus" to SizePrior(3.00f, 11.0f),
    "train" to SizePrior(3.40f, 18.0f),
    "truck" to SizePrior(3.00f, 7.50f),
    "boat" to SizePrior(1.80f, 4.50f),
    "traffic light" to SizePrior(0.90f, 0.30f),
    "fire hydrant" to SizePrior(0.72f, 0.30f),
    "stop sign" to SizePrior(0.75f, 0.75f),
    "parking meter" to SizePrior(1.20f, 0.20f),
    "bench" to SizePrior(0.90f, 1.50f),
    "cat" to SizePrior(0.27f, 0.40f),
    "dog" to SizePrior(0.52f, 0.65f),
    "horse" to SizePrior(1.60f, 2.20f),
    "sheep" to SizePrior(0.90f, 1.10f),
    "cow" to SizePrior(1.40f, 2.20f),
    "backpack" to SizePrior(0.45f, 0.33f),
    "umbrella" to SizePrior(0.90f, 1.00f),
    "handbag" to SizePrior(0.30f, 0.34f),
    "suitcase" to SizePrior(0.68f, 0.48f),
    "bottle" to SizePrior(0.25f, 0.07f),
    "wine glass" to SizePrior(0.20f, 0.08f),
    "cup" to SizePrior(0.10f, 0.08f),
    "bowl" to SizePrior(0.10f, 0.20f),
    "chair" to SizePrior(0.92f, 0.50f),
    "couch" to SizePrior(0.85f, 2.00f),
    "potted plant" to SizePrior(0.60f, 0.40f),
    "bed" to SizePrior(0.55f, 1.90f),
    "dining table" to SizePrior(0.75f, 1.50f),
    "toilet" to SizePrior(0.42f, 0.40f),
    "tv" to SizePrior(0.62f, 1.10f),
    "laptop" to SizePrior(0.25f, 0.35f),
    "mouse" to SizePrior(0.04f, 0.06f),
    "remote" to SizePrior(0.02f, 0.15f),
    "keyboard" to SizePrior(0.03f, 0.45f),
    "cell phone" to SizePrior(0.15f, 0.075f),
    "microwave" to SizePrior(0.30f, 0.50f),
    "oven" to SizePrior(0.60f, 0.60f),
    "toaster" to SizePrior(0.20f, 0.30f),
    "sink" to SizePrior(0.20f, 0.50f),
    "refrigerator" to SizePrior(1.80f, 0.80f),
    "book" to SizePrior(0.24f, 0.16f),
    "clock" to SizePrior(0.30f, 0.30f),
    "vase" to SizePrior(0.30f, 0.20f),
    "scissors" to SizePrior(0.20f, 0.10f),
    "teddy bear" to SizePrior(0.30f, 0.25f),
    "hair drier" to SizePrior(0.15f, 0.20f),
    "toothbrush" to SizePrior(0.18f, 0.02f),
)

internal data class RawDetection(
    val label: String,
    val score: Float,
    val box: RectF,
)

internal data class TrackedObject(
    val id: Int,
    val label: String,
    val score: Float,
    val box: RectF,
    val distanceM: Float,
    val bearingDeg: Float,
    val distanceConfidence: String,
    val firstSeenMs: Long,
    val lastSeenMs: Long,
    val hits: Int,
    val stableMs: Long,
) {
    val centerX: Float get() = (box.left + box.right) / 2f
    val centerY: Float get() = (box.top + box.bottom) / 2f
}

internal object VisionGeometry {
    /**
     * focalPx is the camera focal length expressed in pixels for the analysis
     * image. Distances from bbox height use the same scale for both axes.
     */
    fun distanceMeters(
        prior: SizePrior,
        boxPx: RectF,
        focalPx: Float,
        imageHeightPx: Int,
    ): Pair<Float, String> {
        val heightPx = max(1f, boxPx.height())
        val widthPx = max(1f, boxPx.width())
        val byHeight = prior.heightM * focalPx / heightPx
        val byWidth = prior.widthM * focalPx / widthPx
        val ratio = byHeight / max(0.01f, byWidth)
        val estimate = if (ratio in 0.45f..2.2f) {
            byHeight * 0.72f + byWidth * 0.28f
        } else {
            byHeight
        }
        val clamped = estimate.coerceIn(0.20f, 20f)
        val confidence = when {
            heightPx >= 0.24f * imageHeightPx && byHeight < 9f -> "medium"
            heightPx >= 0.11f * imageHeightPx && byHeight < 14f -> "low"
            else -> "very_low"
        }
        return clamped to confidence
    }

    fun bearingDegrees(centerXNorm: Float, imageWidthPx: Int, focalPx: Float): Float {
        val dx = (centerXNorm - 0.5f) * imageWidthPx
        return (atan((dx / max(1f, focalPx)).toDouble()) * 180.0 / Math.PI).toFloat()
    }

    fun zoneFor(bearing: Float): String = when {
        bearing < -28f -> "far_left"
        bearing < -10f -> "left"
        bearing > 28f -> "far_right"
        bearing > 10f -> "right"
        else -> "center"
    }

    fun heightZoneFor(centerYNorm: Float): String = when {
        centerYNorm < 0.34f -> "high"
        centerYNorm > 0.68f -> "low"
        else -> "middle"
    }

    fun distanceLabel(meters: Float, confidence: String): String {
        if (confidence == "very_low") return "distance unknown"
        if (meters < 0.55f) return "very close"
        val rounded = when {
            meters < 1.0f -> (meters * 10f).toInt() / 10f
            meters < 5.0f -> (meters * 2f).toInt() / 2f
            else -> meters.toInt().toFloat()
        }
        return if (rounded == rounded.toInt().toFloat()) {
            "${rounded.toInt()} metres"
        } else {
            "about $rounded metres"
        }
    }

    fun distanceRange(meters: Float, confidence: String): String {
        if (confidence == "very_low") return "distance unknown"
        val spread = when (confidence) {
            "medium" -> 0.30f
            "low" -> 0.45f
            else -> 0.22f
        }
        val low = max(0.2f, meters * (1f - spread))
        val high = meters * (1f + spread)
        fun one(v: Float): String {
            val r = (v * 10f).toInt() / 10f
            return if (abs(r - r.toInt()) < 0.01f) r.toInt().toString() else r.toString()
        }
        return "${one(low)} to ${one(high)} metres"
    }

    fun iou(a: RectF, b: RectF): Float {
        val left = max(a.left, b.left)
        val top = max(a.top, b.top)
        val right = min(a.right, b.right)
        val bottom = min(a.bottom, b.bottom)
        val inter = max(0f, right - left) * max(0f, bottom - top)
        if (inter <= 0f) return 0f
        val union = a.width() * a.height() + b.width() * b.height() - inter
        return if (union <= 0f) 0f else inter / union
    }
}
