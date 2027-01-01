package dev.sunreader.sun_reader

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.view.View
import android.view.animation.PathInterpolator
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Native overlay placed directly inside Readium's reader FrameLayout.
 * Draws the captured outgoing page bitmap peeling away with a Google Play Books–style
 * 3D page curl (or slide) to reveal the newly turned page already rendered underneath.
 */
class PageCurlOverlayView(context: Context) : View(context) {
    private var outgoingBitmap: Bitmap? = null
    private var progress = 0f
    private var forward = true
    private var effectMode = "curl"
    private var paperColor = Color.parseColor("#FCF9F4")
    private var isDarkPaper = false
    private var animator: ValueAnimator? = null

    private val bitmapPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val curlPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val creasePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = resources.displayMetrics.density * 1f
    }
    private val clipPath = Path()
    private val foldPath = Path()
    private val shadowPath = Path()
    private val curlPath = Path()
    private val dstRect = RectF()
    private val curlBounds = RectF()

    init {
        visibility = GONE
        isClickable = false
        isFocusable = false
    }

    fun setHardwareAccelerationEnabled(enabled: Boolean) {
        val target = if (enabled) LAYER_TYPE_HARDWARE else LAYER_TYPE_SOFTWARE
        if (layerType != target) {
            setLayerType(target, null)
        }
    }

    fun configure(
        effectMode: String,
        paperColor: Int,
        isDarkPaper: Boolean,
        hwAccel: Boolean,
    ) {
        this.effectMode = effectMode
        this.paperColor = paperColor
        this.isDarkPaper = isDarkPaper
        setHardwareAccelerationEnabled(hwAccel)
    }

    fun startInteractiveDrag(bitmap: Bitmap, forward: Boolean, initialProgress: Float) {
        animator?.cancel()
        replaceBitmap(bitmap)
        this.forward = forward
        this.progress = initialProgress.coerceIn(0f, 0.98f)
        visibility = VISIBLE
        invalidate()
    }

    fun updateInteractiveDrag(progress: Float) {
        if (outgoingBitmap == null) return
        this.progress = progress.coerceIn(0f, 0.98f)
        invalidate()
    }

    fun finishAnimation(
        toComplete: Boolean,
        durationMs: Long = 240L,
        onFinished: (() -> Unit)? = null,
    ) {
        if (outgoingBitmap == null) {
            visibility = GONE
            onFinished?.invoke()
            return
        }
        animator?.cancel()
        val start = progress
        val end = if (toComplete) 1f else 0f
        animator = ValueAnimator.ofFloat(start, end).apply {
            duration = durationMs
            interpolator = PathInterpolator(0.22f, 1f, 0.36f, 1f)
            addUpdateListener { anim ->
                progress = anim.animatedValue as Float
                invalidate()
            }
            addListener(
                object : AnimatorListenerAdapter() {
                    private var cancelled = false
                    override fun onAnimationCancel(animation: Animator) {
                        cancelled = true
                    }

                    override fun onAnimationEnd(animation: Animator) {
                        if (!cancelled) {
                            clearState()
                            onFinished?.invoke()
                        }
                    }
                },
            )
            start()
        }
    }

    fun playAutoTurn(bitmap: Bitmap, forward: Boolean) {
        animator?.cancel()
        replaceBitmap(bitmap)
        this.forward = forward
        this.progress = 0f
        visibility = VISIBLE
        val dur = if (effectMode == "curl") 310L else 220L
        finishAnimation(toComplete = true, durationMs = dur)
    }

    fun cancelImmediately() {
        animator?.cancel()
        clearState()
    }

    private fun clearState() {
        visibility = GONE
        replaceBitmap(null)
    }

    private fun replaceBitmap(next: Bitmap?) {
        val old = outgoingBitmap
        outgoingBitmap = next
        if (old != null && old !== next && !old.isRecycled) {
            old.recycle()
        }
    }

    override fun onDetachedFromWindow() {
        animator?.cancel()
        clearState()
        super.onDetachedFromWindow()
    }

    override fun onDraw(canvas: Canvas) {
        val bmp = outgoingBitmap ?: return
        if (bmp.isRecycled || width <= 0 || height <= 0) return

        val w = width.toFloat()
        val h = height.toFloat()
        val t = progress.coerceIn(0f, 1f)
        dstRect.set(0f, 0f, w, h)

        if (effectMode == "slide") {
            drawSlide(canvas, bmp, w, h, t)
        } else {
            drawCurl(canvas, bmp, w, h, t)
        }
    }

    private fun drawSlide(canvas: Canvas, bmp: Bitmap, w: Float, h: Float, t: Float) {
        val dx = if (forward) -t * w else t * w
        canvas.save()
        canvas.translate(dx, 0f)
        canvas.drawBitmap(bmp, null, dstRect, bitmapPaint)
        canvas.restore()

        val shadowW = resources.displayMetrics.density * 24f
        val edgeX = if (forward) (w + dx) else dx
        val left = if (forward) edgeX else edgeX - shadowW
        val right = if (forward) edgeX + shadowW else edgeX
        shadowPaint.shader = LinearGradient(
            if (forward) left else right,
            0f,
            if (forward) right else left,
            0f,
            Color.argb(if (isDarkPaper) 115 else 52, 0, 0, 0),
            Color.TRANSPARENT,
            Shader.TileMode.CLAMP,
        )
        canvas.drawRect(left, 0f, right, h, shadowPaint)
    }

    private fun drawCurl(canvas: Canvas, bmp: Bitmap, w: Float, h: Float, t: Float) {
        val density = resources.displayMetrics.density
        val arc = sin(t * PI).toFloat()
        val basePos = if (forward) (1f - t * 1.18f) else (t * 1.18f - 0.18f)
        val tilt = arc * w * 0.13f

        val topX: Float
        val bottomX: Float
        val ctrlX: Float
        if (forward) {
            topX = (basePos * w + tilt).coerceIn(-w * 0.25f, w * 1.2f)
            bottomX = (basePos * w - tilt * 0.65f).coerceIn(-w * 0.25f, w * 1.2f)
            ctrlX = (topX + bottomX) * 0.5f - arc * 22f * density
        } else {
            topX = (basePos * w - tilt).coerceIn(-w * 0.2f, w * 1.25f)
            bottomX = (basePos * w + tilt * 0.65f).coerceIn(-w * 0.2f, w * 1.25f)
            ctrlX = (topX + bottomX) * 0.5f + arc * 22f * density
        }

        // 1. Draw remaining un-peeled portion of outgoing page.
        clipPath.reset()
        clipPath.moveTo(topX, 0f)
        clipPath.quadTo(ctrlX, h * 0.5f, bottomX, h)
        if (forward) {
            clipPath.lineTo(0f, h)
            clipPath.lineTo(0f, 0f)
        } else {
            clipPath.lineTo(w, h)
            clipPath.lineTo(w, 0f)
        }
        clipPath.close()

        canvas.save()
        canvas.clipPath(clipPath)
        canvas.drawBitmap(bmp, null, dstRect, bitmapPaint)
        canvas.restore()

        // 2. Soft drop shadow cast onto the newly revealed page underneath.
        val shadowDir = if (forward) 1f else -1f
        val shadowW = (14f + 38f * arc) * density
        shadowPath.reset()
        shadowPath.moveTo(topX, 0f)
        shadowPath.quadTo(ctrlX, h * 0.5f, bottomX, h)
        shadowPath.lineTo(bottomX + shadowDir * shadowW, h)
        shadowPath.quadTo(ctrlX + shadowDir * shadowW, h * 0.5f, topX + shadowDir * shadowW, 0f)
        shadowPath.close()

        val sMinX = min(topX, bottomX)
        val sMaxX = max(topX, bottomX)
        val sLeft = if (forward) sMinX else sMaxX - shadowW
        val sRight = if (forward) sMaxX + shadowW else sMaxX
        val maxShadowAlpha = ((if (isDarkPaper) 140 else 64) * (0.45f + 0.55f * arc)).toInt()
        shadowPaint.shader = LinearGradient(
            if (forward) sLeft else sRight,
            0f,
            if (forward) sRight else sLeft,
            0f,
            intArrayOf(
                Color.argb(maxShadowAlpha, 0, 0, 0),
                Color.argb((maxShadowAlpha * 0.35f).toInt(), 0, 0, 0),
                Color.TRANSPARENT,
            ),
            floatArrayOf(0f, 0.45f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawPath(shadowPath, shadowPaint)

        // 3. 3D Curled paper cylinder strip (underside of the turning leaf).
        val curlDir = if (forward) -1f else 1f
        val curlW = (14f + 38f * arc).coerceIn(10f, 54f) * density
        curlPath.reset()
        curlPath.moveTo(topX, 0f)
        curlPath.quadTo(ctrlX, h * 0.5f, bottomX, h)
        curlPath.lineTo(bottomX + curlDir * curlW, h)
        curlPath.quadTo(ctrlX + curlDir * curlW * 1.08f, h * 0.5f, topX + curlDir * curlW, 0f)
        curlPath.close()

        curlPath.computeBounds(curlBounds, true)
        val curlEdge = blendColor(paperColor, Color.BLACK, if (isDarkPaper) 0.35f else 0.14f)
        val curlHighlight = blendColor(paperColor, Color.WHITE, if (isDarkPaper) 0.16f else 0.52f)
        val curlWarm = blendColor(
            paperColor,
            if (isDarkPaper) Color.WHITE else Color.parseColor("#DCCFB8"),
            if (isDarkPaper) 0.08f else 0.34f,
        )
        curlPaint.shader = LinearGradient(
            if (forward) curlBounds.right else curlBounds.left,
            0f,
            if (forward) curlBounds.left else curlBounds.right,
            0f,
            intArrayOf(
                withAlpha(curlEdge, 242),
                withAlpha(curlHighlight, 245),
                withAlpha(curlWarm, 232),
                withAlpha(paperColor, 0),
            ),
            floatArrayOf(0f, 0.28f, 0.68f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawPath(curlPath, curlPaint)

        // 4. Crisp leading crease stroke.
        foldPath.reset()
        foldPath.moveTo(topX, 0f)
        foldPath.quadTo(ctrlX, h * 0.5f, bottomX, h)
        creasePaint.color = Color.argb(if (isDarkPaper) 120 else 38, 0, 0, 0)
        canvas.drawPath(foldPath, creasePaint)
    }

    private fun blendColor(a: Int, b: Int, ratio: Float): Int {
        val inv = 1f - ratio
        val r = (Color.red(a) * inv + Color.red(b) * ratio).toInt().coerceIn(0, 255)
        val g = (Color.green(a) * inv + Color.green(b) * ratio).toInt().coerceIn(0, 255)
        val bl = (Color.blue(a) * inv + Color.blue(b) * ratio).toInt().coerceIn(0, 255)
        return Color.rgb(r, g, bl)
    }

    private fun withAlpha(color: Int, alpha: Int): Int =
        Color.argb(alpha.coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))
}
