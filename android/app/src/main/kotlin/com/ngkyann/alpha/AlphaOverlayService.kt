package com.ngkyann.alpha

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * True OS-level floating AI chat bubble overlay rendered above other apps via
 * Android WindowManager (SYSTEM_ALERT_WINDOW).
 *
 * Interaction:
 * - Tucks softly to edge after [autoTuckSeconds] idle.
 * - Tap 1 while tucked -> wakes to full brightness & pulls inside edge.
 * - Tap 2 while awake -> expands compact control card (Open chat / Hide).
 * - Drag freely anywhere; snaps to left/right edge on release.
 */
class AlphaOverlayService : Service() {
    companion object {
        const val ACTION_SHOW = "com.ngkyann.alpha.overlay.SHOW"
        const val ACTION_HIDE = "com.ngkyann.alpha.overlay.HIDE"
        const val EXTRA_CONVERSATION_ID = "conversation_id"
        const val EXTRA_IS_TEMP = "is_temp_chat"
        const val EXTRA_TITLE = "title"
        const val EXTRA_AUTO_TUCK_SECONDS = "auto_tuck_seconds"
        const val EXTRA_LAUNCH_FROM_BUBBLE = "launch_from_bubble"

        private const val CHANNEL_ID = "alpha_overlay_channel"
        private const val NOTIFICATION_ID = 4201
    }

    private lateinit var windowManager: WindowManager
    private var bubbleView: View? = null
    private var panelView: View? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var panelParams: WindowManager.LayoutParams? = null

    private val handler = Handler(Looper.getMainLooper())
    private var tuckRunnable: Runnable? = null

    private var conversationId: String? = null
    private var isTempChat: Boolean = true
    private var chatTitle: String = "Alpha"
    private var autoTuckSeconds: Int = 5
    private var isTucked: Boolean = false
    private var isExpanded: Boolean = false
    private var snappedRight: Boolean = true

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_HIDE) {
            stopSelf()
            return START_NOT_STICKY
        }

        conversationId = intent?.getStringExtra(EXTRA_CONVERSATION_ID)?.takeIf { it.isNotBlank() }
        isTempChat = intent?.getBooleanExtra(EXTRA_IS_TEMP, conversationId == null) ?: (conversationId == null)
        chatTitle = intent?.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
            ?: if (isTempChat) "Temp Chat (24h)" else "Alpha"
        autoTuckSeconds = (intent?.getIntExtra(EXTRA_AUTO_TUCK_SECONDS, 5) ?: 5).coerceIn(2, 30)

        startForegroundCompat()
        ensureBubbleAttached()
        updatePanelContent()
        scheduleTuck()
        return START_STICKY
    }

    override fun onDestroy() {
        cancelTuck()
        removePanel()
        removeBubble()
        super.onDestroy()
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        resources.displayMetrics,
    ).toInt()

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Alpha Floating Bubble",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Keeps Alpha's floating chat bubble active outside the app."
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = buildLaunchIntent().apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openPi = PendingIntent.getActivity(this, 1, openIntent, piFlags)

        val stopIntent = Intent(this, AlphaOverlayService::class.java).apply {
            action = ACTION_HIDE
        }
        val stopPi = PendingIntent.getService(this, 2, stopIntent, piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val subtitle = if (isTempChat) "Temp Chat (24h)" else chatTitle
        return builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Alpha")
            .setContentText(subtitle)
            .setOngoing(true)
            .setContentIntent(openPi)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Hide",
                    stopPi,
                ).build(),
            )
            .build()
    }

    private fun startForegroundCompat() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun overlayWindowType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun buildCircularLogoBitmap(sizePx: Int): Bitmap {
        val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val clipPath = Path().apply {
            addCircle(sizePx / 2f, sizePx / 2f, sizePx / 2f, Path.Direction.CW)
        }
        canvas.clipPath(clipPath)
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#0A0A14") }
        canvas.drawRect(0f, 0f, sizePx.toFloat(), sizePx.toFloat(), bgPaint)

        val rawIcon = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)
        if (rawIcon != null) {
            val scale = 1.24f
            val dstSize = (sizePx * scale).toInt()
            val offset = (sizePx - dstSize) / 2
            val scaled = Bitmap.createScaledBitmap(rawIcon, dstSize, dstSize, true)
            canvas.drawBitmap(scaled, offset.toFloat(), offset.toFloat(), Paint(Paint.FILTER_BITMAP_FLAG))
            if (scaled != rawIcon) scaled.recycle()
            rawIcon.recycle()
        }
        return output
    }

    private fun ensureBubbleAttached() {
        if (bubbleView != null) {
            updateBubbleAppearance()
            return
        }
        val sizePx = dp(56)
        val screenWidth = resources.displayMetrics.widthPixels
        val screenHeight = resources.displayMetrics.heightPixels

        val params = WindowManager.LayoutParams(
            sizePx,
            sizePx,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenWidth - sizePx - dp(10)
            y = (screenHeight * 0.58f).toInt().coerceIn(dp(48), screenHeight - sizePx - dp(64))
        }

        val container = FrameLayout(this).apply {
            elevation = dp(8).toFloat()
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#0A0A14"))
                setStroke(dp(1), if (isTempChat) Color.parseColor("#F59E0B") else Color.parseColor("#4F46E5"))
            }
        }
        val image = ImageView(this).apply {
            setImageBitmap(buildCircularLogoBitmap(sizePx))
            scaleType = ImageView.ScaleType.CENTER_CROP
        }
        container.addView(
            image,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false

        container.setOnTouchListener { _, event ->
            val p = bubbleParams ?: return@setOnTouchListener false
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    cancelTuck()
                    downX = event.rawX
                    downY = event.rawY
                    startX = p.x
                    startY = p.y
                    dragged = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - downX).toInt()
                    val dy = (event.rawY - downY).toInt()
                    if (abs(dx) > dp(6) || abs(dy) > dp(6)) {
                        dragged = true
                        isTucked = false
                        container.alpha = 1f
                        removePanel()
                        isExpanded = false
                    }
                    if (dragged) {
                        val maxX = (resources.displayMetrics.widthPixels - sizePx).coerceAtLeast(0)
                        val maxY = (resources.displayMetrics.heightPixels - sizePx - dp(24)).coerceAtLeast(dp(24))
                        p.x = (startX + dx).coerceIn(0, maxX)
                        p.y = (startY + dy).coerceIn(dp(24), maxY)
                        try {
                            windowManager.updateViewLayout(container, p)
                        } catch (_: IllegalArgumentException) {}
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    if (dragged) {
                        val sw = resources.displayMetrics.widthPixels
                        snappedRight = (p.x + sizePx / 2) >= sw / 2
                        p.x = if (snappedRight) sw - sizePx - dp(10) else dp(10)
                        try {
                            windowManager.updateViewLayout(container, p)
                        } catch (_: IllegalArgumentException) {}
                        scheduleTuck()
                    } else if (event.actionMasked == MotionEvent.ACTION_UP) {
                        handleBubbleTap()
                    }
                    true
                }
                else -> false
            }
        }

        bubbleParams = params
        bubbleView = container
        try {
            windowManager.addView(container, params)
        } catch (_: Exception) {
            bubbleView = null
            stopSelf()
        }
    }

    private fun handleBubbleTap() {
        if (isTucked) {
            isTucked = false
            updateBubbleAppearance()
            scheduleTuck()
            return
        }
        if (isExpanded) {
            isExpanded = false
            removePanel()
            scheduleTuck()
        } else {
            isExpanded = true
            cancelTuck()
            showPanel()
        }
    }

    private fun updateBubbleAppearance() {
        val v = bubbleView ?: return
        val p = bubbleParams ?: return
        val sizePx = dp(56)
        val sw = resources.displayMetrics.widthPixels
        val tuckOffset = (sizePx * 0.45f).toInt()
        p.x = if (snappedRight) {
            sw - sizePx - dp(10) + if (isTucked) tuckOffset else 0
        } else {
            dp(10) - if (isTucked) tuckOffset else 0
        }
        v.alpha = if (isTucked) 0.45f else 1.0f
        (v.background as? GradientDrawable)?.setStroke(
            dp(1),
            if (isTempChat) Color.parseColor("#F59E0B") else Color.parseColor("#4F46E5"),
        )
        try {
            windowManager.updateViewLayout(v, p)
        } catch (_: IllegalArgumentException) {}
    }

    private fun scheduleTuck() {
        cancelTuck()
        if (isExpanded) return
        val runnable = Runnable {
            if (!isExpanded) {
                isTucked = true
                updateBubbleAppearance()
            }
        }
        tuckRunnable = runnable
        handler.postDelayed(runnable, autoTuckSeconds * 1000L)
    }

    private fun cancelTuck() {
        tuckRunnable?.let { handler.removeCallbacks(it) }
        tuckRunnable = null
    }

    private fun buildLaunchIntent(): Intent {
        return Intent(this, MainActivity::class.java).apply {
            putExtra(EXTRA_LAUNCH_FROM_BUBBLE, true)
            putExtra(EXTRA_IS_TEMP, isTempChat)
            if (!isTempChat && !conversationId.isNullOrBlank()) {
                putExtra(EXTRA_CONVERSATION_ID, conversationId)
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
    }

    private fun showPanel() {
        removePanel()
        val bp = bubbleParams ?: return
        val cardWidth = dp(248)
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            elevation = dp(12).toFloat()
            background = GradientDrawable().apply {
                cornerRadius = dp(16).toFloat()
                setColor(Color.parseColor("#181822"))
                setStroke(dp(1), if (isTempChat) Color.parseColor("#F59E0B") else Color.parseColor("#3B3B52"))
            }
        }

        val badge = TextView(this).apply {
            text = if (isTempChat) "TEMP CHAT • 24H" else "ALPHA"
            setTextColor(if (isTempChat) Color.parseColor("#FBBF24") else Color.parseColor("#93C5FD"))
            textSize = 10f
        }
        val titleView = TextView(this).apply {
            text = chatTitle
            setTextColor(Color.WHITE)
            textSize = 14f
            maxLines = 1
        }
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(10), 0, 0)
        }
        val openBtn = TextView(this).apply {
            text = "Open Chat"
            setTextColor(Color.WHITE)
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(Color.parseColor("#2563EB"))
            }
            setOnClickListener {
                startActivity(buildLaunchIntent())
                removePanel()
                isExpanded = false
                scheduleTuck()
            }
        }
        val hideBtn = TextView(this).apply {
            text = "Hide"
            setTextColor(Color.parseColor("#E5E7EB"))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(Color.parseColor("#2D2D3D"))
            }
            setOnClickListener { stopSelf() }
        }
        row.addView(openBtn, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
            marginEnd = dp(8)
        })
        row.addView(hideBtn, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT))

        card.addView(badge)
        card.addView(titleView)
        card.addView(row)

        val sw = resources.displayMetrics.widthPixels
        val sh = resources.displayMetrics.heightPixels
        val params = WindowManager.LayoutParams(
            cardWidth,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = if (snappedRight) (sw - cardWidth - dp(14)).coerceAtLeast(dp(8)) else dp(14)
            y = (bp.y - dp(112)).coerceIn(dp(40), (sh - dp(160)).coerceAtLeast(dp(40)))
        }
        panelParams = params
        panelView = card
        try {
            windowManager.addView(card, params)
        } catch (_: Exception) {
            panelView = null
        }
    }

    private fun updatePanelContent() {
        if (isExpanded) showPanel()
        val notification = buildNotification()
        val manager = getSystemService(NotificationManager::class.java)
        manager.notify(NOTIFICATION_ID, notification)
    }

    private fun removePanel() {
        val v = panelView ?: return
        panelView = null
        try {
            windowManager.removeView(v)
        } catch (_: IllegalArgumentException) {}
    }

    private fun removeBubble() {
        val v = bubbleView ?: return
        bubbleView = null
        try {
            windowManager.removeView(v)
        } catch (_: IllegalArgumentException) {}
    }
}
