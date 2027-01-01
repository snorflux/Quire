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
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.view.View
import android.view.animation.PathInterpolator
import kotlin.math.PI
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.sin

/**
 * Native 60/120fps overlay hosted in MainActivity's content container aligned to
 * the reader viewport. Renders a Google Play Books–style 3D curled paper flap
 * (opaque cylinder back + mirrored faint back-print + perpendicular cast shadow)
 * or crisp paper slide over the already-turned page underneath.
 */
class PageCurlOverlayView(context: Context) : View(context) {
    private var outgoingBitmap: Bitmap? = null
    private var progress = 0f
    private var forward = true
    private var effectMode = "curl"
    private var paperColor = Color.parseColor("#FCF9F4")
    private var isDarkPaper = false
    private var warmOverlayColor = Color.TRANSPARENT
    private var dimOverlayAlpha = 0f
    private var animator: ValueAnimator? = null

    private val bitmapPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val backPrintPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val curlPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val overlayPaint = Paint()
    private val creasePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = resources.displayMetrics.density * 1.1f
    }

    private val outClipPath = Path()
    private val flapPath = Path()
    private val srcRect = Rect()
    private val dstRect = RectF()

    val isBusy: Boolean
        get() = outgoingBitmap != null || animator?.isRunning == true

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
        warmOverlayColor: Int = Color.TRANSPARENT,
        dimOverlayAlpha: Float = 0f,
    ) {
        this.effectMode = effectMode
        this.paperColor = paperColor
        this.isDarkPaper = isDarkPaper
        this.warmOverlayColor = warmOverlayColor
        this.dimOverlayAlpha = dimOverlayAlpha.coerceIn(0f, 0.72f)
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

    /**
     * Holds the outgoing snapshot at progress 0 for 1 vsync frame so Readium's
     * WebView completes its instant jump underneath, then animates cleanly.
     */
    fun playAutoTurn(bitmap: Bitmap, forward: Boolean) {
        animator?.cancel()
        replaceBitmap(bitmap)
        this.forward = forward
        this.progress = 0f
        visibility = VISIBLE
        invalidate()
        val dur = if (effectMode == "curl") 320L else 220L
        postOnAnimation {
            if (outgoingBitmap === bitmap) {
                finishAnimation(toComplete = true, durationMs = dur)
            }
        }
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
        val inset = if (bmp.width > 8 && bmp.height > 8) 2 else 0
        srcRect.set(inset, inset, bmp.width - inset, bmp.height - inset)
        dstRect.set(0f, 0f, w, h)

        if (effectMode == "slide") {
            drawSlide(canvas, bmp, w, h, t)
        } else {
            drawGooglePlayCurl(canvas, bmp, w, h, t)
        }
    }

    private fun drawSlide(canvas: Canvas, bmp: Bitmap, w: Float, h: Float, t: Float) {
        val dx = if (forward) -t * w else t * w
        canvas.save()
        canvas.translate(dx, 0f)
        canvas.drawBitmap(bmp, srcRect, dstRect, bitmapPaint)
        canvas.restore()

        val shadowW = resources.displayMetrics.density * 26f
        val edgeX = if (forward) (w + dx) else dx
        val left = if (forward) edgeX else edgeX - shadowW
        val right = if (forward) edgeX + shadowW else edgeX
        shadowPaint.shader = LinearGradient(
            if (forward) left else right,
            0f,
            if (forward) right else left,
            0f,
            Color.argb(if (isDarkPaper) 125 else 54, 0, 0, 0),
            Color.TRANSPARENT,
            Shader.TileMode.CLAMP,
        )
        canvas.drawRect(left, 0f, right, h, shadowPaint)
    }

    private fun drawGooglePlayCurl(canvas: Canvas, bmp: Bitmap, w: Float, h: Float, t: Float) {
        val density = resources.displayMetrics.density
        val arc = sin(t * PI).toFloat()
        val maxSpan = hypot(w.toDouble(), h.toDouble()).toFloat()

        // Fold line pivot sweeps across the page; lower corner leads gently mid-turn.
        val pivotX = if (forward) w * (1.02f - t * 1.16f) else w * (t * 1.16f - 0.14f)
        val pivotY = h * 0.56f
        val tiltDeg = (if (forward) -8.5f else 8.5f) * arc
        val bowX = (if (forward) -16f else 16f) * density * arc

        canvas.save()
        canvas.translate(pivotX, pivotY)
        canvas.rotate(tiltDeg)

        // 1. Outgoing un-peeled page on the leading side of the curved fold.
        outClipPath.reset()
        outClipPath.moveTo(0f, -maxSpan)
        outClipPath.quadTo(bowX, 0f, 0f, maxSpan)
        if (forward) {
            outClipPath.lineTo(-maxSpan * 1.5f, maxSpan)
            outClipPath.lineTo(-maxSpan * 1.5f, -maxSpan)
        } else {
            outClipPath.lineTo(maxSpan * 1.5f, maxSpan)
            outClipPath.lineTo(maxSpan * 1.5f, -maxSpan)
        }
        outClipPath.close()

        canvas.save()
        canvas.clipPath(outClipPath)
        canvas.rotate(-tiltDeg)
        canvas.translate(-pivotX, -pivotY)
        canvas.drawBitmap(bmp, srcRect, dstRect, bitmapPaint)
        canvas.restore()

        // 2. Soft cast shadow falling onto the newly revealed page underneath.
        val shadowDir = if (forward) 1f else -1f
        val shadowW = (18f + 42f * arc) * density
        shadowPaint.shader = LinearGradient(
            0f,
            0f,
            shadowDir * shadowW,
            0f,
            intArrayOf(
                Color.argb(((if (isDarkPaper) 170 else 72) * (0.45f + 0.55f * arc)).toInt(), 0, 0, 0),
                Color.argb(((if (isDarkPaper) 64 else 24) * (0.45f + 0.55f * arc)).toInt(), 0, 0, 0),
                Color.TRANSPARENT,
            ),
            floatArrayOf(0f, 0.42f, 1f),
            Shader.TileMode.CLAMP,
        )
        flapPath.reset()
        flapPath.moveTo(0f, -maxSpan)
        flapPath.quadTo(bowX, 0f, 0f, maxSpan)
        flapPath.lineTo(shadowDir * shadowW, maxSpan)
        flapPath.quadTo(bowX + shadowDir * shadowW, 0f, shadowDir * shadowW, -maxSpan)
        flapPath.close()
        canvas.drawPath(flapPath, shadowPaint)

        // 3. Opaque 3D curled back-of-page flap + subtle mirrored ghost print.
        val flapDir = if (forward) -1f else 1f
        val flapW = min(w * 0.40f, (26f * density + w * 0.28f * arc))
        flapPath.reset()
        flapPath.moveTo(0f, -maxSpan)
        flapPath.quadTo(bowX, 0f, 0f, maxSpan)
        flapPath.lineTo(flapDir * flapW, maxSpan)
        flapPath.quadTo(bowX + flapDir * flapW * 1.05f, 0f, flapDir * flapW, -maxSpan)
        flapPath.close()

        val curlEdge = blendColor(paperColor, Color.BLACK, if (isDarkPaper) 0.28f else 0.14f)
        val curlHighlight = blendColor(paperColor, Color.WHITE, if (isDarkPaper) 0.16f else 0.58f)
        val curlBack = blendColor(
            paperColor,
            if (isDarkPaper) Color.WHITE else Color.parseColor("#E6D9C3"),
            if (isDarkPaper) 0.08f else 0.42f,
        )
        val curlOuterShadow = blendColor(paperColor, Color.BLACK, if (isDarkPaper) 0.42f else 0.16f)

        curlPaint.shader = LinearGradient(
            0f,
            0f,
            flapDir * flapW,
            0f,
            intArrayOf(
                curlEdge,
                curlHighlight,
                curlBack,
                curlOuterShadow,
            ),
            floatArrayOf(0f, 0.22f, 0.78f, 1f),
            Shader.TileMode.CLAMP,
        )

        canvas.save()
        canvas.clipPath(flapPath)
        canvas.drawPath(flapPath, curlPaint)

        // Horizontally mirrored faint back-print inside the curled flap (like real paper).
        backPrintPaint.xfermode = if (isDarkPaper) PorterDuffXfermode(PorterDuff.Mode.SCREEN) else null
        backPrintPaint.alpha = if (isDarkPaper) 44 else 36
        canvas.save()
        canvas.scale(-1f, 1f)
        canvas.rotate(-tiltDeg)
        canvas.translate(-pivotX, -pivotY)
        canvas.drawBitmap(bmp, srcRect, dstRect, backPrintPaint)
        canvas.restore()

        drawTintOverlays(canvas, -maxSpan, -maxSpan, maxSpan, maxSpan)
        canvas.restore()

        // Outer edge drop shadow cast back onto the outgoing page behind the flap.
        val backShadowW = 14f * density * arc
        shadowPaint.shader = LinearGradient(
            flapDir * flapW,
            0f,
            flapDir * (flapW + backShadowW),
            0f,
            Color.argb(if (isDarkPaper) 110 else 44, 0, 0, 0),
            Color.TRANSPARENT,
            Shader.TileMode.CLAMP,
        )
        flapPath.reset()
        flapPath.moveTo(flapDir * flapW, -maxSpan)
        flapPath.quadTo(bowX + flapDir * flapW * 1.05f, 0f, flapDir * flapW, maxSpan)
        flapPath.lineTo(flapDir * (flapW + backShadowW), maxSpan)
        flapPath.quadTo(bowX + flapDir * (flapW + backShadowW), 0f, flapDir * (flapW + backShadowW), -maxSpan)
        flapPath.close()
        canvas.drawPath(flapPath, shadowPaint)

        // Crisp fold crease stroke along u = 0.
        flapPath.reset()
        flapPath.moveTo(0f, -maxSpan)
        flapPath.quadTo(bowX, 0f, 0f, maxSpan)
        creasePaint.color = Color.argb(if (isDarkPaper) 130 else 42, 0, 0, 0)
        canvas.drawPath(flapPath, creasePaint)

        canvas.restore()
    }

    private fun drawTintOverlays(canvas: Canvas, left: Float, top: Float, right: Float, bottom: Float) {
        if (Color.alpha(warmOverlayColor) > 0) {
            overlayPaint.color = warmOverlayColor
            canvas.drawRect(left, top, right, bottom, overlayPaint)
        }
        if (dimOverlayAlpha > 0.01f) {
            overlayPaint.color = Color.argb((dimOverlayAlpha * 255).toInt().coerceIn(0, 200), 0, 0, 0)
            canvas.drawRect(left, top, right, bottom, overlayPaint)
        }
    }

    private fun blendColor(a: Int, b: Int, ratio: Float): Int {
        val inv = 1f - ratio
        val r = (Color.red(a) * inv + Color.red(b) * ratio).toInt().coerceIn(0, 255)
        val g = (Color.green(a) * inv + Color.green(b) * ratio).toInt().coerceIn(0, 255)
        val bl = (Color.blue(a) * inv + Color.blue(b) * ratio).toInt().coerceIn(0, 255)
        return Color.rgb(r, g, bl)
    }
}
