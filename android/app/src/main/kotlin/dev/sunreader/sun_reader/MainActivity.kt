package dev.sunreader.sun_reader

import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Rect
import android.os.Build
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.view.ActionMode
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.PixelCopy
import android.view.SurfaceView
import android.view.VelocityTracker
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.webkit.WebView
import android.widget.FrameLayout
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.core.content.IntentCompat
import androidx.fragment.app.Fragment
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.abs

class MainActivity : AudioServiceFragmentActivity() {
    private var volumeKeyCaptureEnabled = false
    private var hardwareKeySink: EventChannel.EventSink? = null
    private var folderWatcherSink: EventChannel.EventSink? = null
    private var shareIntentSink: EventChannel.EventSink? = null
    private val pendingSharedPaths = mutableListOf<String>()
    private var pendingFolderResult: MethodChannel.Result? = null
    private var pendingWatchedFolderResult: MethodChannel.Result? = null
    private var pendingLocalNetworkResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeUserCss: String? = null
    private var activeFontFamily: String? = null
    private var activeFontBase64: String? = null
    private var activeFontFormat: String? = null
    private var hardwareAccelerationEnabled = true

    // Native page-turn curl state for Readium EPUB/CBZ views
    private var effectsActive = false
    private var effectsMode = "curl"
    private var effectsPaperColor = Color.parseColor("#FCF9F4")
    private var effectsIsDark = false
    private var effectsEInk = false
    private var effectsScrollMode = false
    private var effectsChromeVisible = false
    private var effectsModalOpen = false
    private var effectsWarmOverlayColor = Color.TRANSPARENT
    private var effectsDimAlpha = 0f
    private val effectsViewportRect = Rect()
    private var hasEffectsViewportRect = false
    private var inTextSelectionMode = false
    private var forwardingSyntheticCancel = false
    private var touchTracking = false
    private var isCurlDragging = false
    private var dragRejected = false
    private var curlForward = true
    private var downX = 0f
    private var downY = 0f
    private var downTime = 0L
    private var lastCurlX = 0f
    private var downCaptureGen = 0
    private var downEdgeBitmap: Bitmap? = null
    private var pendingSnapshotConsumer: ((Bitmap?) -> Unit)? = null
    private var velocityTracker: VelocityTracker? = null
    private val tempRect = Rect()
    private val tempLoc = IntArray(2)
    private val containerLoc = IntArray(2)
    private val touchSlop by lazy { ViewConfiguration.get(this).scaledTouchSlop.toFloat() }

    private val supportedExtensions = setOf("epub", "cbz", "pdf")

    private val openDocumentTreeLauncher =
        registerForActivityResult(ActivityResultContracts.OpenDocumentTree()) { treeUri ->
            val watchResult = pendingWatchedFolderResult
            if (watchResult != null) {
                pendingWatchedFolderResult = null
                if (treeUri == null) {
                    watchResult.success(null)
                    return@registerForActivityResult
                }
                runCatching {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                }
                watchResult.success(treeUri.toString())
                return@registerForActivityResult
            }

            val result = pendingFolderResult
            pendingFolderResult = null
            if (result == null) return@registerForActivityResult
            if (treeUri == null) {
                result.success(emptyList<String>())
                return@registerForActivityResult
            }
            ioExecutor.execute {
                val paths = collectBooksFromTree(treeUri)
                runOnUiThread { result.success(paths) }
            }
        }

    private val localNetworkPermLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            val res = pendingLocalNetworkResult
            pendingLocalNetworkResult = null
            res?.success(granted)
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractIncomingUris(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val paths = extractIncomingUris(intent)
        if (paths.isNotEmpty()) {
            shareIntentSink?.success(paths)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "dev.sunreader/local_network").setMethodCallHandler { call, result ->
            when (call.method) {
                "ensureAccess" -> {
                    if (Build.VERSION.SDK_INT < 37) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    val perm = "android.permission.ACCESS_LOCAL_NETWORK"
                    val granted = ContextCompat.checkSelfPermission(this, perm) ==
                        PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                    } else if (pendingLocalNetworkResult != null) {
                        result.error("BUSY", "Permission request already active", null)
                    } else {
                        pendingLocalNetworkResult = result
                        localNetworkPermLauncher.launch(perm)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "dev.sunreader/hardware_keys").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(true)
                "setVolumeKeyInterception" -> {
                    volumeKeyCaptureEnabled = call.argument<Boolean>("enabled") ?: false
                    result.success(volumeKeyCaptureEnabled)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "dev.sunreader/hardware_keys_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    hardwareKeySink = events
                }

                override fun onCancel(args: Any?) {
                    hardwareKeySink = null
                    volumeKeyCaptureEnabled = false
                }
            },
        )

        MethodChannel(messenger, "dev.sunreader/folder_watcher").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(true)
                "pickFolderBooks" -> {
                    if (pendingFolderResult != null || pendingWatchedFolderResult != null) {
                        result.error("BUSY", "Folder picker already active", null)
                    } else {
                        pendingFolderResult = result
                        openDocumentTreeLauncher.launch(null)
                    }
                }
                "selectWatchedFolder" -> {
                    if (pendingFolderResult != null || pendingWatchedFolderResult != null) {
                        result.error("BUSY", "Folder picker already active", null)
                    } else {
                        pendingWatchedFolderResult = result
                        openDocumentTreeLauncher.launch(null)
                    }
                }
                "scanWatchedFolder" -> {
                    val uriStr = call.argument<String>("uri")
                    if (uriStr.isNullOrBlank()) {
                        result.success(emptyList<String>())
                    } else {
                        ioExecutor.execute {
                            val paths = runCatching {
                                collectBooksFromTree(Uri.parse(uriStr))
                            }.getOrDefault(emptyList())
                            runOnUiThread { result.success(paths) }
                        }
                    }
                }
                "releaseWatchedFolder" -> {
                    val uriStr = call.argument<String>("uri")
                    if (!uriStr.isNullOrBlank()) {
                        runCatching {
                            contentResolver.releasePersistableUriPermission(
                                Uri.parse(uriStr),
                                Intent.FLAG_GRANT_READ_URI_PERMISSION,
                            )
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "dev.sunreader/folder_watcher_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    folderWatcherSink = events
                }

                override fun onCancel(args: Any?) {
                    folderWatcherSink = null
                }
            },
        )

        MethodChannel(messenger, "dev.sunreader/share_intent").setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialFiles" -> {
                    val items = pendingSharedPaths.toList()
                    pendingSharedPaths.clear()
                    result.success(items)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "dev.sunreader/share_intent_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    shareIntentSink = events
                }

                override fun onCancel(args: Any?) {
                    shareIntentSink = null
                }
            },
        )

        MethodChannel(messenger, "dev.sunreader/reader_css").setMethodCallHandler { call, result ->
            when (call.method) {
                "injectCss" -> {
                    activeUserCss = call.argument<String>("css")
                    activeFontFamily = call.argument<String>("fontFamily")
                    activeFontBase64 = call.argument<String>("fontBase64")
                    activeFontFormat = call.argument<String>("fontFormat")
                    applyUserStyleToWebViews()
                    // Re-apply briefly later in case Readium finishes attaching new chapter WebViews.
                    mainHandler.postDelayed({ applyUserStyleToWebViews() }, 250)
                    result.success(null)
                }
                "clearCss" -> {
                    activeUserCss = null
                    activeFontFamily = null
                    activeFontBase64 = null
                    activeFontFormat = null
                    clearUserStyleFromWebViews()
                    result.success(null)
                }
                "isHardwareAccelerationSupported" -> result.success(true)
                "setHardwareAcceleration" -> {
                    hardwareAccelerationEnabled = call.argument<Boolean>("enabled") ?: true
                    applyLayerTypeToWebViews()
                    ensurePageCurlOverlay()?.setHardwareAccelerationEnabled(hardwareAccelerationEnabled)
                    mainHandler.postDelayed({ applyLayerTypeToWebViews() }, 250)
                    result.success(null)
                }
                "setReaderEffectsConfig" -> {
                    effectsActive = call.argument<Boolean>("active") ?: false
                    effectsMode = call.argument<String>("effect") ?: "curl"
                    effectsPaperColor = (call.argument<Number>("paperColor")?.toInt())
                        ?: Color.parseColor("#FCF9F4")
                    effectsIsDark = call.argument<Boolean>("isDark") ?: false
                    effectsEInk = call.argument<Boolean>("eInk") ?: false
                    effectsScrollMode = call.argument<Boolean>("scrollMode") ?: false
                    effectsChromeVisible = call.argument<Boolean>("chromeVisible") ?: false
                    effectsModalOpen = call.argument<Boolean>("modalOpen") ?: false
                    hardwareAccelerationEnabled = call.argument<Boolean>("hwAccel") ?: true
                    effectsWarmOverlayColor =
                        (call.argument<Number>("warmOverlayColor")?.toInt()) ?: Color.TRANSPARENT
                    effectsDimAlpha =
                        (call.argument<Number>("dimAlpha")?.toFloat()) ?: 0f

                    val leftPx = (call.argument<Number>("leftPx")?.toInt()) ?: 0
                    val topPx = (call.argument<Number>("topPx")?.toInt()) ?: 0
                    val widthPx = (call.argument<Number>("widthPx")?.toInt()) ?: 0
                    val heightPx = (call.argument<Number>("heightPx")?.toInt()) ?: 0
                    if (widthPx > 0 && heightPx > 0) {
                        effectsViewportRect.set(leftPx, topPx, leftPx + widthPx, topPx + heightPx)
                        hasEffectsViewportRect = true
                    } else if (!effectsActive) {
                        hasEffectsViewportRect = false
                    }

                    if (!effectsActive || effectsEInk || effectsScrollMode || effectsMode == "none" ||
                        effectsChromeVisible || effectsModalOpen
                    ) {
                        findPageCurlOverlay()?.cancelImmediately()
                    } else {
                        ensurePageCurlOverlay()?.let { overlay ->
                            overlay.configure(
                                effectMode = effectsMode,
                                paperColor = effectsPaperColor,
                                isDarkPaper = effectsIsDark,
                                hwAccel = hardwareAccelerationEnabled,
                                warmOverlayColor = effectsWarmOverlayColor,
                                dimOverlayAlpha = effectsDimAlpha,
                            )
                            syncOverlayBounds(overlay)
                        }
                    }
                    result.success(null)
                }
                "turnPage" -> {
                    val forward = call.argument<Boolean>("forward") ?: true
                    val handled = triggerNativeTurnPage(forward)
                    result.success(handled)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun applyUserStyleToWebViews() {
        applyLayerTypeToWebViews()
        val css = activeUserCss ?: return
        val js = buildStyleInjectionScript(
            css = css,
            fontFamily = activeFontFamily,
            fontBase64 = activeFontBase64,
            fontFormat = activeFontFormat,
        )
        runOnWebViews { webView -> webView.evaluateJavascript(js, null) }
    }

    private fun applyLayerTypeToWebViews() {
        val layerType = if (hardwareAccelerationEnabled) {
            View.LAYER_TYPE_HARDWARE
        } else {
            View.LAYER_TYPE_SOFTWARE
        }
        runOnWebViews { webView ->
            if (webView.layerType != layerType) {
                webView.setLayerType(layerType, null)
            }
        }
    }

    private fun clearUserStyleFromWebViews() {
        val js = "(function(){var el=document.getElementById('sun-reader-user-css');if(el)el.remove();})();"
        runOnWebViews { webView -> webView.evaluateJavascript(js, null) }
    }

    private fun runOnWebViews(action: (WebView) -> Unit) {
        val seen = LinkedHashSet<WebView>()
        val roots = listOfNotNull(findNavigatorFragment()?.view, window?.decorView)
        for (root in roots) {
            val queue = ArrayDeque<View>()
            queue.add(root)
            while (queue.isNotEmpty()) {
                val v = queue.removeFirst()
                if (v is WebView) {
                    if (seen.add(v)) action(v)
                } else if (v is ViewGroup) {
                    for (i in 0 until v.childCount) {
                        queue.add(v.getChildAt(i))
                    }
                }
            }
        }
    }

    private fun buildStyleInjectionScript(
        css: String,
        fontFamily: String?,
        fontBase64: String?,
        fontFormat: String?,
    ): String {
        val mime = if (fontFormat == "opentype") "font/otf" else "font/ttf"
        val formatHint = fontFormat ?: "truetype"
        val fontCss = if (!fontFamily.isNullOrBlank() && !fontBase64.isNullOrBlank()) {
            "@font-face { font-family: \"$fontFamily\"; src: url(\"data:$mime;base64,$fontBase64\") format(\"$formatHint\"); font-weight: 100 900; font-style: normal; }\n"
        } else {
            ""
        }
        val combinedCss = org.json.JSONObject.quote(fontCss + css)
        val fontFaceJs = if (!fontFamily.isNullOrBlank() && !fontBase64.isNullOrBlank()) {
            val quotedFamily = org.json.JSONObject.quote(fontFamily)
            "try { var ff = new FontFace($quotedFamily, 'url(data:$mime;base64,$fontBase64)'); ff.load().then(function(loaded){ document.fonts.add(loaded); }); } catch(e) {}"
        } else {
            ""
        }
        return """
            (function() {
                $fontFaceJs
                var id = 'sun-reader-user-css';
                var style = document.getElementById(id);
                if (!style) {
                    style = document.createElement('style');
                    style.id = id;
                    (document.head || document.documentElement).appendChild(style);
                }
                style.textContent = $combinedCss;
            })();
        """.trimIndent()
    }

    private fun collectBooksFromTree(treeUri: Uri): List<String> {
        val collected = mutableListOf<String>()
        val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
        walkTreeDirectory(treeUri, rootDocId, collected)
        return collected
    }

    private fun walkTreeDirectory(treeUri: Uri, parentDocId: String, out: MutableList<String>) {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            val mimeIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)
            while (cursor.moveToNext()) {
                val docId = cursor.getString(idIdx)
                val name = cursor.getString(nameIdx) ?: continue
                val mime = cursor.getString(mimeIdx) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    walkTreeDirectory(treeUri, docId, out)
                } else {
                    val ext = name.substringAfterLast('.', "").lowercase()
                    if (ext in supportedExtensions) {
                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                        copyUriToCache(docUri, name)?.let(out::add)
                    }
                }
            }
        }
    }

    private fun extractIncomingUris(intent: Intent?): List<String> {
        if (intent == null) return emptyList()
        val uris = when (intent.action) {
            Intent.ACTION_VIEW -> listOfNotNull(intent.data)
            Intent.ACTION_SEND -> listOfNotNull(
                IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java),
            )
            Intent.ACTION_SEND_MULTIPLE -> IntentCompat.getParcelableArrayListExtra(
                intent,
                Intent.EXTRA_STREAM,
                Uri::class.java,
            ) ?: emptyList()
            else -> emptyList()
        }
        val copied = uris.mapNotNull { copyUriToCache(it, null) }
        if (shareIntentSink == null) {
            pendingSharedPaths.addAll(copied)
        }
        return copied
    }

    private fun copyUriToCache(uri: Uri, overrideName: String?): String? {
        return runCatching {
            val dir = File(cacheDir, "incoming").apply { mkdirs() }
            val name = overrideName ?: resolveDisplayName(uri) ?: "imported_${System.currentTimeMillis()}"
            val dest = File(dir, name)
            contentResolver.openInputStream(uri)?.use { input ->
                dest.outputStream().use { output -> input.copyTo(output) }
            } ?: return null
            dest.absolutePath
        }.getOrNull()
    }

    private fun resolveDisplayName(uri: Uri): String? {
        if (uri.scheme == "file") return uri.lastPathSegment
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return cursor.getString(idx)
            }
        }
        return null
    }

    override fun onActionModeStarted(mode: ActionMode?) {
        inTextSelectionMode = true
        super.onActionModeStarted(mode)
    }

    override fun onActionModeFinished(mode: ActionMode?) {
        inTextSelectionMode = false
        super.onActionModeFinished(mode)
    }

    private fun shouldInterceptPageCurl(): Boolean =
        effectsActive &&
            !effectsEInk &&
            !effectsScrollMode &&
            effectsMode != "none" &&
            !effectsChromeVisible &&
            !effectsModalOpen &&
            !inTextSelectionMode

    private fun findNavigatorFragment(): Fragment? =
        supportFragmentManager.findFragmentByTag("NAVIGATOR_READER_FRAGMENT")

    private fun contentHost(): FrameLayout? =
        window?.findViewById(android.R.id.content)

    private fun findPageCurlOverlay(): PageCurlOverlayView? =
        contentHost()?.findViewWithTag("sun_page_curl_overlay") as? PageCurlOverlayView

    private fun ensurePageCurlOverlay(): PageCurlOverlayView? {
        val host = contentHost() ?: return null
        val existing = host.findViewWithTag<View>("sun_page_curl_overlay") as? PageCurlOverlayView
        if (existing != null) return existing
        return PageCurlOverlayView(this).apply {
            tag = "sun_page_curl_overlay"
            configure(
                effectsMode,
                effectsPaperColor,
                effectsIsDark,
                hardwareAccelerationEnabled,
                effectsWarmOverlayColor,
                effectsDimAlpha,
            )
            host.addView(
                this,
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT,
                ),
            )
            syncOverlayBounds(this)
        }
    }

    private fun resolveScreenViewportRect(contentView: View): Rect? {
        if (hasEffectsViewportRect && effectsViewportRect.width() > 0 && effectsViewportRect.height() > 0) {
            return Rect(effectsViewportRect)
        }
        val host = contentHost() ?: return null
        if (contentView.width <= 0 || contentView.height <= 0) return null
        contentView.getLocationOnScreen(tempLoc)
        val l = tempLoc[0]
        val t = tempLoc[1]
        if (l == 0 && t == 0 && host.height > contentView.height + 16) {
            // VirtualDisplay fallback: center within host window if locationOnScreen isn't projected.
            val topPad = ((host.height - contentView.height) / 2).coerceAtLeast(0)
            return Rect(0, topPad, contentView.width, topPad + contentView.height)
        }
        return Rect(l, t, l + contentView.width, t + contentView.height)
    }

    private fun syncOverlayBounds(overlay: PageCurlOverlayView) {
        val host = contentHost() ?: return
        val readerFrag = findNavigatorFragment()
        val contentView = (readerFrag?.view as? FrameLayout)?.getChildAt(0)
        val rect = if (hasEffectsViewportRect) {
            Rect(effectsViewportRect)
        } else if (contentView != null) {
            resolveScreenViewportRect(contentView)
        } else {
            null
        } ?: return

        host.getLocationOnScreen(containerLoc)
        val lp = (overlay.layoutParams as? FrameLayout.LayoutParams)
            ?: FrameLayout.LayoutParams(rect.width(), rect.height())
        val targetLeft = (rect.left - containerLoc[0]).coerceAtLeast(0)
        val targetTop = (rect.top - containerLoc[1]).coerceAtLeast(0)
        if (lp.width != rect.width() ||
            lp.height != rect.height() ||
            lp.leftMargin != targetLeft ||
            lp.topMargin != targetTop
        ) {
            lp.width = rect.width()
            lp.height = rect.height()
            lp.leftMargin = targetLeft
            lp.topMargin = targetTop
            overlay.layoutParams = lp
        }
    }

    private fun findFlutterSurfaceView(): SurfaceView? {
        val decor = window?.decorView ?: return null
        val q = ArrayDeque<View>()
        q.add(decor)
        while (q.isNotEmpty()) {
            val v = q.removeFirst()
            if (v is SurfaceView && v.holder.surface?.isValid == true && v.width > 0 && v.height > 0) {
                return v
            }
            if (v is ViewGroup) {
                for (i in 0 until v.childCount) q.add(v.getChildAt(i))
            }
        }
        return null
    }

    private fun captureReaderSurfaceAsync(
        screenRect: Rect,
        fallbackView: View,
        onCaptured: (Bitmap?) -> Unit,
    ) {
        val sv = findFlutterSurfaceView()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
            sv != null &&
            screenRect.width() > 0 &&
            screenRect.height() > 0
        ) {
            sv.getLocationOnScreen(containerLoc)
            val sr = Rect(
                (screenRect.left - containerLoc[0]).coerceIn(0, sv.width - 1),
                (screenRect.top - containerLoc[1]).coerceIn(0, sv.height - 1),
                (screenRect.right - containerLoc[0]).coerceIn(1, sv.width),
                (screenRect.bottom - containerLoc[1]).coerceIn(1, sv.height),
            )
            val scale = 0.75f
            val bw = (sr.width() * scale).toInt().coerceAtLeast(1)
            val bh = (sr.height() * scale).toInt().coerceAtLeast(1)
            val bmp = runCatching {
                Bitmap.createBitmap(bw, bh, Bitmap.Config.ARGB_8888)
            }.getOrNull()
            if (bmp != null && sr.width() > 0 && sr.height() > 0) {
                runCatching {
                    PixelCopy.request(
                        sv,
                        sr,
                        bmp,
                        { code ->
                            if (code == PixelCopy.SUCCESS) {
                                onCaptured(bmp)
                            } else {
                                bmp.recycle()
                                onCaptured(captureReaderSnapshot(fallbackView))
                            }
                        },
                        mainHandler,
                    )
                }.onSuccess {
                    return
                }.onFailure {
                    bmp.recycle()
                }
            }
        }
        onCaptured(captureReaderSnapshot(fallbackView))
    }

    private fun discardDownBitmap() {
        downEdgeBitmap?.let { if (!it.isRecycled) it.recycle() }
        downEdgeBitmap = null
    }

    private fun configureOverlay(overlay: PageCurlOverlayView) {
        overlay.configure(
            effectsMode,
            effectsPaperColor,
            effectsIsDark,
            hardwareAccelerationEnabled,
            effectsWarmOverlayColor,
            effectsDimAlpha,
        )
        syncOverlayBounds(overlay)
    }

    private fun startCurlDragAndTurn(
        bmp: Bitmap,
        readerFrag: Fragment,
        overlay: PageCurlOverlayView,
        width: Float,
    ) {
        configureOverlay(overlay)
        val p = (if (curlForward) (downX - lastCurlX) else (lastCurlX - downX)) / width
        overlay.startInteractiveDrag(bmp, curlForward, p)
        mainHandler.post {
            performNavigatorTurn(readerFrag, curlForward, animated = false)
        }
    }

    private fun captureReaderSnapshot(contentView: View): Bitmap? {
        val w = contentView.width
        val h = contentView.height
        if (w <= 0 || h <= 0) return null
        val scale = 0.75f
        val bw = (w * scale).toInt().coerceAtLeast(1)
        val bh = (h * scale).toInt().coerceAtLeast(1)
        return runCatching {
            val bmp = Bitmap.createBitmap(bw, bh, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            canvas.drawColor(effectsPaperColor)
            canvas.scale(scale, scale)
            contentView.draw(canvas)
            bmp
        }.getOrNull()
    }

    private fun canTurnPage(readerRoot: ViewGroup, forward: Boolean): Boolean {
        val dir = if (forward) 1 else -1
        var activeWebView: WebView? = null
        var legacyPager: View? = null
        var viewPager2: View? = null
        val rootRect = Rect()
        readerRoot.getGlobalVisibleRect(rootRect)
        val centerX = rootRect.centerX()

        val queue = ArrayDeque<View>()
        queue.add(readerRoot)
        while (queue.isNotEmpty()) {
            val v = queue.removeFirst()
            if (v is WebView && v.isShown && v.width > 0) {
                if (v.getGlobalVisibleRect(tempRect) && centerX in tempRect.left..tempRect.right) {
                    activeWebView = v
                } else if (activeWebView == null) {
                    activeWebView = v
                }
            } else if (v.javaClass.name == "androidx.viewpager2.widget.ViewPager2") {
                viewPager2 = v
            } else if (v.javaClass.name.contains("ViewPager") && legacyPager == null) {
                legacyPager = v
            }
            if (v is ViewGroup) {
                for (i in 0 until v.childCount) {
                    queue.add(v.getChildAt(i))
                }
            }
        }

        if (activeWebView != null && activeWebView.canScrollHorizontally(dir)) {
            return true
        }
        if (legacyPager != null) {
            val ok = runCatching {
                val currentItem = legacyPager.javaClass.getMethod("getCurrentItem").invoke(legacyPager) as Int
                val adapter = legacyPager.javaClass.getMethod("getAdapter").invoke(legacyPager)
                val count = (adapter?.javaClass?.getMethod("getCount")?.invoke(adapter) as? Int) ?: 0
                if (forward) currentItem < count - 1 else currentItem > 0
            }.getOrNull()
            if (ok != null) return ok
        }
        if (viewPager2 != null) {
            val ok = runCatching {
                val currentItem = viewPager2.javaClass.getMethod("getCurrentItem").invoke(viewPager2) as Int
                val adapter = viewPager2.javaClass.getMethod("getAdapter").invoke(viewPager2)
                val itemCount = (adapter?.javaClass?.getMethod("getItemCount")?.invoke(adapter) as? Int) ?: 0
                if (forward) currentItem < itemCount - 1 else currentItem > 0
            }.getOrNull()
            if (ok != null) return ok
        }
        return true
    }

    private fun performNavigatorTurn(readerFrag: Fragment, forward: Boolean, animated: Boolean): Boolean {
        val methodName = if (forward) "goForward" else "goBackward"
        val candidates = buildList {
            addAll(readerFrag.childFragmentManager.fragments)
            add(readerFrag)
        }
        for (target in candidates) {
            val moved = runCatching {
                val method = target.javaClass.getMethod(methodName, Boolean::class.javaPrimitiveType)
                method.invoke(target, animated) as? Boolean
            }.getOrNull()
            if (moved != null) return moved
        }
        return false
    }

    private fun triggerNativeTurnPage(forward: Boolean): Boolean {
        if (!effectsActive || effectsEInk || effectsScrollMode || effectsMode == "none") {
            return false
        }
        val readerFrag = findNavigatorFragment() ?: return false
        val readerRoot = readerFrag.view as? FrameLayout ?: return false
        val contentView = readerRoot.getChildAt(0) ?: return false
        val overlay = ensurePageCurlOverlay() ?: return false
        val screenRect = resolveScreenViewportRect(contentView) ?: return false
        overlay.configure(
            effectsMode,
            effectsPaperColor,
            effectsIsDark,
            hardwareAccelerationEnabled,
            effectsWarmOverlayColor,
            effectsDimAlpha,
        )
        syncOverlayBounds(overlay)

        if (!canTurnPage(readerRoot, forward)) return false
        findPageCurlOverlay()?.cancelImmediately()
        downCaptureGen++
        val gen = downCaptureGen
        discardDownBitmap()
        pendingSnapshotConsumer = null
        captureReaderSurfaceAsync(screenRect, contentView) { bmp ->
            if (gen != downCaptureGen) {
                bmp?.recycle()
                return@captureReaderSurfaceAsync
            }
            if (bmp != null) {
                configureOverlay(overlay)
                overlay.playAutoTurn(bmp, forward)
            }
            performNavigatorTurn(readerFrag, forward, animated = false)
        }
        return true
    }

    private fun sendSyntheticCancel(source: MotionEvent) {
        forwardingSyntheticCancel = true
        val cancel = MotionEvent.obtain(source).apply { action = MotionEvent.ACTION_CANCEL }
        try {
            super.dispatchTouchEvent(cancel)
        } finally {
            cancel.recycle()
            forwardingSyntheticCancel = false
        }
    }

    override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
        if (forwardingSyntheticCancel) return super.dispatchTouchEvent(ev)

        if (!shouldInterceptPageCurl()) {
            if (touchTracking) {
                touchTracking = false
                isCurlDragging = false
                dragRejected = false
                downCaptureGen++
                discardDownBitmap()
                pendingSnapshotConsumer = null
                velocityTracker?.recycle()
                velocityTracker = null
            }
            return super.dispatchTouchEvent(ev)
        }

        val readerFrag = findNavigatorFragment()
        val readerRoot = readerFrag?.view as? FrameLayout
        val contentView = readerRoot?.getChildAt(0)
        if (readerFrag == null || readerRoot == null || contentView == null || contentView.width <= 0) {
            return super.dispatchTouchEvent(ev)
        }

        val viewportRect = resolveScreenViewportRect(contentView) ?: return super.dispatchTouchEvent(ev)
        val left = viewportRect.left.toFloat()
        val top = viewportRect.top.toFloat()
        val width = viewportRect.width().toFloat()
        val height = viewportRect.height().toFloat()
        val edgeStripPx = 24f * resources.displayMetrics.density

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                touchTracking = false
                isCurlDragging = false
                dragRejected = false
                downCaptureGen++
                discardDownBitmap()
                pendingSnapshotConsumer = null
                velocityTracker?.recycle()
                velocityTracker = null

                if (ev.pointerCount == 1 &&
                    ev.rawX >= left + edgeStripPx &&
                    ev.rawX <= left + width - edgeStripPx &&
                    ev.rawY >= top &&
                    ev.rawY <= top + height
                ) {
                    findPageCurlOverlay()?.cancelImmediately()
                    touchTracking = true
                    downX = ev.rawX
                    downY = ev.rawY
                    lastCurlX = ev.rawX
                    downTime = SystemClock.uptimeMillis()
                    val gen = downCaptureGen
                    captureReaderSurfaceAsync(viewportRect, contentView) { bmp ->
                        if (gen != downCaptureGen) {
                            bmp?.recycle()
                            return@captureReaderSurfaceAsync
                        }
                        val consumer = pendingSnapshotConsumer
                        if (consumer != null) {
                            pendingSnapshotConsumer = null
                            consumer(bmp)
                        } else if (touchTracking && !isCurlDragging && downEdgeBitmap == null) {
                            downEdgeBitmap = bmp
                        } else {
                            bmp?.recycle()
                        }
                    }
                }
                return super.dispatchTouchEvent(ev)
            }

            MotionEvent.ACTION_MOVE -> {
                if (!touchTracking) return super.dispatchTouchEvent(ev)
                if (ev.pointerCount > 1) {
                    if (isCurlDragging) {
                        val hadPending = pendingSnapshotConsumer != null
                        pendingSnapshotConsumer = null
                        isCurlDragging = false
                        if (!hadPending) {
                            performNavigatorTurn(readerFrag, !curlForward, animated = false)
                            findPageCurlOverlay()?.finishAnimation(toComplete = false, durationMs = 180L)
                        }
                    }
                    touchTracking = false
                    dragRejected = true
                    downCaptureGen++
                    discardDownBitmap()
                    velocityTracker?.recycle()
                    velocityTracker = null
                    return super.dispatchTouchEvent(ev)
                }

                val dx = ev.rawX - downX
                val dy = ev.rawY - downY
                if (!isCurlDragging && !dragRejected) {
                    if (abs(dy) > touchSlop && abs(dy) > abs(dx)) {
                        dragRejected = true
                        downCaptureGen++
                        discardDownBitmap()
                        return super.dispatchTouchEvent(ev)
                    }
                    if (abs(dx) > touchSlop && abs(dx) > abs(dy) * 1.15f) {
                        val forward = dx < 0f
                        val overlay = ensurePageCurlOverlay()
                        if (overlay != null && canTurnPage(readerRoot, forward)) {
                            isCurlDragging = true
                            curlForward = forward
                            lastCurlX = ev.rawX
                            velocityTracker = VelocityTracker.obtain().apply { addMovement(ev) }
                            sendSyntheticCancel(ev)
                            val ready = downEdgeBitmap?.also { downEdgeBitmap = null }
                            if (ready != null) {
                                startCurlDragAndTurn(ready, readerFrag, overlay, width)
                            } else {
                                pendingSnapshotConsumer = { bmp ->
                                    if (isCurlDragging && bmp != null) {
                                        startCurlDragAndTurn(bmp, readerFrag, overlay, width)
                                    } else {
                                        bmp?.recycle()
                                    }
                                }
                            }
                            return true
                        }
                        dragRejected = true
                        downCaptureGen++
                        discardDownBitmap()
                    }
                }

                if (isCurlDragging) {
                    lastCurlX = ev.rawX
                    velocityTracker?.addMovement(ev)
                    val p = (if (curlForward) (downX - ev.rawX) else (ev.rawX - downX)) / width
                    findPageCurlOverlay()?.updateInteractiveDrag(p)
                    return true
                }
                return super.dispatchTouchEvent(ev)
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                if (!touchTracking) return super.dispatchTouchEvent(ev)
                touchTracking = false

                if (isCurlDragging) {
                    isCurlDragging = false
                    val vt = velocityTracker
                    velocityTracker = null
                    vt?.addMovement(ev)
                    vt?.computeCurrentVelocity(1000)
                    val vx = vt?.xVelocity ?: 0f
                    vt?.recycle()

                    val p = (if (curlForward) (downX - ev.rawX) else (ev.rawX - downX)) / width
                    val flickSpeed = if (curlForward) -vx else vx
                    val committed = ev.actionMasked == MotionEvent.ACTION_UP &&
                        (p > 0.16f || flickSpeed > 350f * resources.displayMetrics.density)

                    if (pendingSnapshotConsumer != null) {
                        if (committed) {
                            val overlay = ensurePageCurlOverlay()
                            val turnForward = curlForward
                            pendingSnapshotConsumer = { bmp ->
                                if (bmp != null && overlay != null) {
                                    configureOverlay(overlay)
                                    overlay.playAutoTurn(bmp, turnForward)
                                    mainHandler.post {
                                        performNavigatorTurn(readerFrag, turnForward, animated = false)
                                    }
                                } else {
                                    bmp?.recycle()
                                    performNavigatorTurn(readerFrag, turnForward, animated = false)
                                }
                            }
                        } else {
                            downCaptureGen++
                            pendingSnapshotConsumer = null
                        }
                        return true
                    }

                    downCaptureGen++
                    if (committed) {
                        findPageCurlOverlay()?.finishAnimation(toComplete = true, durationMs = 220L)
                    } else {
                        performNavigatorTurn(readerFrag, !curlForward, animated = false)
                        findPageCurlOverlay()?.finishAnimation(toComplete = false, durationMs = 200L)
                    }
                    return true
                }

                val elapsed = SystemClock.uptimeMillis() - downTime
                val relX = (downX - left) / width
                val isTap = ev.actionMasked == MotionEvent.ACTION_UP &&
                    !dragRejected &&
                    abs(ev.rawX - downX) < touchSlop &&
                    abs(ev.rawY - downY) < touchSlop &&
                    elapsed < 260L

                if (isTap && (relX < 0.24f || relX > 0.76f)) {
                    val forward = relX > 0.76f
                    val overlay = ensurePageCurlOverlay()
                    if (overlay != null && canTurnPage(readerRoot, forward)) {
                        sendSyntheticCancel(ev)
                        val ready = downEdgeBitmap?.also { downEdgeBitmap = null }
                        if (ready != null) {
                            downCaptureGen++
                            configureOverlay(overlay)
                            overlay.playAutoTurn(ready, forward)
                            mainHandler.post {
                                performNavigatorTurn(readerFrag, forward, animated = false)
                            }
                        } else {
                            pendingSnapshotConsumer = { bmp ->
                                if (bmp != null) {
                                    configureOverlay(overlay)
                                    overlay.playAutoTurn(bmp, forward)
                                    mainHandler.post {
                                        performNavigatorTurn(readerFrag, forward, animated = false)
                                    }
                                } else {
                                    performNavigatorTurn(readerFrag, forward, animated = false)
                                }
                            }
                        }
                        return true
                    }
                }
                downCaptureGen++
                discardDownBitmap()
                pendingSnapshotConsumer = null
                return super.dispatchTouchEvent(ev)
            }
        }
        return super.dispatchTouchEvent(ev)
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (!volumeKeyCaptureEnabled) return super.dispatchKeyEvent(event)

        val keyName = when (event.keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> "volume_up"
            KeyEvent.KEYCODE_VOLUME_DOWN -> "volume_down"
            else -> return super.dispatchKeyEvent(event)
        }

        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            hardwareKeySink?.success(keyName)
        }
        return true
    }

    override fun onDestroy() {
        discardDownBitmap()
        pendingSnapshotConsumer = null
        velocityTracker?.recycle()
        velocityTracker = null
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
