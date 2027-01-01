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
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.lang.ref.WeakReference
import kotlin.math.abs

/**
 * True OS-level floating AI chat bubble overlay rendered above other apps via
 * Android WindowManager (SYSTEM_ALERT_WINDOW).
 *
 * Features:
 * - Tucks softly to edge after [autoTuckSeconds] idle.
 * - Tap 1 while tucked -> wakes to full brightness & pulls inside edge.
 * - Tap 2 while awake -> opens Zalo-style AI chat panel directly over other apps.
 * - Hold bubble for 5 seconds -> disables bubble in Settings and removes overlay.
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
        const val EXTRA_IS_VI = "is_vi"
        const val EXTRA_LAUNCH_FROM_BUBBLE = "launch_from_bubble"

        private const val CHANNEL_ID = "alpha_overlay_channel"
        private const val NOTIFICATION_ID = 4201
        private const val HOLD_DISABLE_MS = 5000L
        private const val REPLY_TIMEOUT_MS = 45000L

        var activeInstance: WeakReference<AlphaOverlayService>? = null
        var onSendPromptListener: ((prompt: String, conversationId: String?, isTempChat: Boolean) -> Unit)? = null
        var onHoldDisabledListener: (() -> Unit)? = null

        fun pushReply(text: String, isDone: Boolean, isError: Boolean) {
            activeInstance?.get()?.updateAssistantReply(text, isDone, isError)
        }
    }

    private data class OverlayMessage(val isUser: Boolean, var text: String, var isError: Boolean = false)

    private lateinit var windowManager: WindowManager
    private var bubbleView: View? = null
    private var panelView: View? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var panelParams: WindowManager.LayoutParams? = null
    private var messagesContainer: LinearLayout? = null
    private var messagesScrollView: ScrollView? = null
    private var lastAssistantTextView: TextView? = null
    private var sendBtnView: TextView? = null
    private var inputField: EditText? = null

    private val handler = Handler(Looper.getMainLooper())
    private var tuckRunnable: Runnable? = null
    private var holdDisableRunnable: Runnable? = null
    private var holdVisualRunnable: Runnable? = null
    private var replyTimeoutRunnable: Runnable? = null

    private var conversationId: String? = null
    private var isTempChat: Boolean = true
    private var chatTitle: String = "Alpha"
    private var autoTuckSeconds: Int = 5
    private var isVi: Boolean = true
    private var isTucked: Boolean = false
    private var isExpanded: Boolean = false
    private var snappedRight: Boolean = true
    private var awaitingReply: Boolean = false
    private val messages = mutableListOf<OverlayMessage>()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        activeInstance = WeakReference(this)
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
        isVi = intent?.getBooleanExtra(EXTRA_IS_VI, isVi) ?: isVi
        chatTitle = intent?.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
            ?: if (isTempChat) {
                if (isVi) "Chat tạm (24h)" else "Temp Chat (24h)"
            } else {
                "Alpha"
            }
        autoTuckSeconds = (intent?.getIntExtra(EXTRA_AUTO_TUCK_SECONDS, 5) ?: 5).coerceIn(2, 30)

        startForegroundCompat()
        ensureBubbleAttached()
        updatePanelContent()
        scheduleTuck()
        return START_STICKY
    }

    override fun onDestroy() {
        if (activeInstance?.get() === this) activeInstance = null
        cancelTuck()
        cancelHoldDisable()
        cancelReplyTimeout()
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
                    "Alpha Bubble",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Alpha overlay bubble"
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
        val subtitle = if (isTempChat) {
            if (isVi) "Chat tạm • 24h" else "Temp Chat • 24h"
        } else {
            chatTitle
        }
        return builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Alpha")
            .setContentText(subtitle)
            .setOngoing(true)
            .setContentIntent(openPi)
            .addAction(
                Notification.Action.Builder(null, if (isVi) "Ẩn" else "Hide", stopPi).build(),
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
        var disabledByHold = false

        container.setOnTouchListener { view, event ->
            val p = bubbleParams ?: return@setOnTouchListener false
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    cancelTuck()
                    cancelHoldDisable()
                    downX = event.rawX
                    downY = event.rawY
                    startX = p.x
                    startY = p.y
                    dragged = false
                    disabledByHold = false
                    // Delay red-border/shrink visual cue so quick taps & drags don't flash red.
                    val visualRunnable = Runnable {
                        if (!dragged) {
                            container.animate().scaleX(0.88f).scaleY(0.88f).setDuration(180).start()
                            (container.background as? GradientDrawable)?.setStroke(dp(2), Color.parseColor("#EF4444"))
                        }
                    }
                    holdVisualRunnable = visualRunnable
                    handler.postDelayed(visualRunnable, 350L)
                    val runnable = Runnable {
                        if (!dragged) {
                            disabledByHold = true
                            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                            // Persist directly so disabling survives if Flutter process was killed.
                            getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                                .edit()
                                .putBoolean("flutter.bubble_enabled", false)
                                .apply()
                            onHoldDisabledListener?.invoke()
                            stopSelf()
                        }
                    }
                    holdDisableRunnable = runnable
                    handler.postDelayed(runnable, HOLD_DISABLE_MS)
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - downX).toInt()
                    val dy = (event.rawY - downY).toInt()
                    if (abs(dx) > dp(6) || abs(dy) > dp(6)) {
                        dragged = true
                        cancelHoldDisable()
                        restoreBubbleVisual(container)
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
                    cancelHoldDisable()
                    restoreBubbleVisual(container)
                    if (disabledByHold) return@setOnTouchListener true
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

    private fun restoreBubbleVisual(container: View) {
        container.animate().scaleX(1f).scaleY(1f).setDuration(140).start()
        (container.background as? GradientDrawable)?.setStroke(
            dp(1),
            if (isTempChat) Color.parseColor("#F59E0B") else Color.parseColor("#4F46E5"),
        )
    }

    private fun cancelHoldDisable() {
        holdDisableRunnable?.let { handler.removeCallbacks(it) }
        holdDisableRunnable = null
        holdVisualRunnable?.let { handler.removeCallbacks(it) }
        holdVisualRunnable = null
    }

    private fun cancelReplyTimeout() {
        replyTimeoutRunnable?.let { handler.removeCallbacks(it) }
        replyTimeoutRunnable = null
    }

    private fun scheduleReplyTimeout() {
        cancelReplyTimeout()
        val runnable = Runnable {
            if (awaitingReply) {
                awaitingReply = false
                sendBtnView?.alpha = 1f
                if (messages.isNotEmpty() && !messages.last().isUser && messages.last().text == "...") {
                    messages.last().text = if (isVi) "Hết thời gian chờ phản hồi." else "Response timed out."
                    messages.last().isError = true
                    if (isExpanded) renderMessages()
                }
            }
        }
        replyTimeoutRunnable = runnable
        handler.postDelayed(runnable, REPLY_TIMEOUT_MS)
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

    private fun sendPromptFromPanel() {
        val field = inputField ?: return
        val text = field.text?.toString()?.trim().orEmpty()
        if (text.isEmpty() || awaitingReply) return
        val listener = onSendPromptListener
        if (listener == null) {
            startActivity(buildLaunchIntent())
            removePanel()
            isExpanded = false
            return
        }
        field.setText("")
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        imm.hideSoftInputFromWindow(field.windowToken, 0)

        messages.add(OverlayMessage(isUser = true, text = text))
        messages.add(OverlayMessage(isUser = false, text = "..."))
        awaitingReply = true
        sendBtnView?.alpha = 0.5f
        scheduleReplyTimeout()
        renderMessages()
        listener.invoke(text, conversationId, isTempChat)
    }

    private fun updateAssistantReply(text: String, isDone: Boolean, isError: Boolean) {
        handler.post {
            val updatedInPlace: Boolean
            if (messages.isEmpty() || messages.last().isUser) {
                messages.add(OverlayMessage(isUser = false, text = text, isError = isError))
                updatedInPlace = false
            } else {
                messages.last().text = text
                messages.last().isError = isError
                updatedInPlace = !isError && lastAssistantTextView != null
            }
            if (isDone) {
                cancelReplyTimeout()
                awaitingReply = false
                sendBtnView?.alpha = 1f
            }
            if (isExpanded) {
                if (updatedInPlace) {
                    // Fast path: mutate streaming TextView directly instead of
                    // rebuilding the entire message tree on every chunk.
                    lastAssistantTextView?.text = text
                    messagesScrollView?.post {
                        messagesScrollView?.fullScroll(View.FOCUS_DOWN)
                    }
                } else {
                    renderMessages()
                }
            }
        }
    }

    private fun renderMessages() {
        val container = messagesContainer ?: return
        container.removeAllViews()
        lastAssistantTextView = null
        if (messages.isEmpty()) {
            val hint = TextView(this).apply {
                text = if (isVi) "Hỏi nhanh Alpha..." else "Ask Alpha..."
                setTextColor(Color.parseColor("#9CA3AF"))
                textSize = 13f
                gravity = Gravity.CENTER
                setPadding(dp(12), dp(24), dp(12), dp(24))
            }
            container.addView(hint)
            return
        }
        for (i in messages.indices) {
            val msg = messages[i]
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = if (msg.isUser) Gravity.END else Gravity.START
                setPadding(0, dp(3), 0, dp(3))
            }
            val bubble = TextView(this).apply {
                text = msg.text
                textSize = 13f
                setTextColor(
                    when {
                        msg.isError -> Color.parseColor("#FCA5A5")
                        msg.isUser -> Color.WHITE
                        else -> Color.parseColor("#F3F4F6")
                    },
                )
                setPadding(dp(10), dp(7), dp(10), dp(7))
                maxWidth = dp(240)
                background = GradientDrawable().apply {
                    cornerRadius = dp(12).toFloat()
                    setColor(
                        when {
                            msg.isError -> Color.parseColor("#451A1A")
                            msg.isUser -> Color.parseColor("#2563EB")
                            else -> Color.parseColor("#2A2A38")
                        },
                    )
                }
            }
            if (!msg.isUser && i == messages.lastIndex) {
                lastAssistantTextView = bubble
            }
            row.addView(bubble)
            container.addView(
                row,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
        messagesScrollView?.post {
            messagesScrollView?.fullScroll(View.FOCUS_DOWN)
        }
    }

    private fun showPanel() {
        removePanel()
        val sw = resources.displayMetrics.widthPixels
        val sh = resources.displayMetrics.heightPixels
        val cardWidth = (sw - dp(24)).coerceAtMost(dp(336))
        val cardHeight = (sh * 0.48f).toInt().coerceIn(dp(260), dp(420))

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            elevation = dp(14).toFloat()
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(Color.parseColor("#16161F"))
                setStroke(dp(1), if (isTempChat) Color.parseColor("#F59E0B") else Color.parseColor("#3B3B52"))
            }
        }

        // Header
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(8), dp(8), dp(8))
            background = GradientDrawable().apply {
                cornerRadii = floatArrayOf(
                    dp(18).toFloat(), dp(18).toFloat(),
                    dp(18).toFloat(), dp(18).toFloat(),
                    0f, 0f, 0f, 0f,
                )
                setColor(Color.parseColor("#202030"))
            }
        }
        val titleCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val titleView = TextView(this).apply {
            text = chatTitle
            setTextColor(Color.WHITE)
            textSize = 13.5f
            maxLines = 1
        }
        val badgeView = TextView(this).apply {
            text = if (isTempChat) "24h" else "Alpha"
            setTextColor(if (isTempChat) Color.parseColor("#FBBF24") else Color.parseColor("#93C5FD"))
            textSize = 10f
        }
        titleCol.addView(titleView)
        titleCol.addView(badgeView)

        val openBtn = TextView(this).apply {
            text = if (isVi) "Mở" else "Open"
            setTextColor(Color.parseColor("#93C5FD"))
            textSize = 12f
            setPadding(dp(10), dp(6), dp(10), dp(6))
            setOnClickListener {
                startActivity(buildLaunchIntent())
                removePanel()
                isExpanded = false
                scheduleTuck()
            }
        }
        val collapseBtn = TextView(this).apply {
            text = "−"
            setTextColor(Color.parseColor("#E5E7EB"))
            textSize = 18f
            setPadding(dp(10), dp(2), dp(10), dp(2))
            setOnClickListener {
                removePanel()
                isExpanded = false
                scheduleTuck()
            }
        }
        header.addView(titleCol, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        header.addView(openBtn)
        header.addView(collapseBtn)

        // Messages list
        val msgList = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(msgList)
        }
        messagesContainer = msgList
        messagesScrollView = scroll

        // Input row
        val inputRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(6), dp(10), dp(10))
        }
        val edit = EditText(this).apply {
            hint = if (isVi) "Nhắn Alpha..." else "Message Alpha..."
            setHintTextColor(Color.parseColor("#9CA3AF"))
            setTextColor(Color.WHITE)
            textSize = 13.5f
            maxLines = 3
            imeOptions = EditorInfo.IME_ACTION_SEND
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(14).toFloat()
                setColor(Color.parseColor("#252534"))
                setStroke(dp(1), Color.parseColor("#3B3B52"))
            }
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_SEND) {
                    sendPromptFromPanel()
                    true
                } else {
                    false
                }
            }
        }
        val sendBtn = TextView(this).apply {
            text = if (isVi) "Gửi" else "Send"
            setTextColor(Color.WHITE)
            textSize = 13f
            gravity = Gravity.CENTER
            alpha = if (awaitingReply) 0.5f else 1f
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(12).toFloat()
                setColor(Color.parseColor("#2563EB"))
            }
            setOnClickListener { sendPromptFromPanel() }
        }
        inputField = edit
        sendBtnView = sendBtn
        inputRow.addView(edit, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
            marginEnd = dp(8)
        })
        inputRow.addView(sendBtn, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT))

        card.addView(header)
        card.addView(scroll, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
        card.addView(inputRow)
        renderMessages()

        // Allow soft keyboard input directly inside the overlay chat panel.
        val params = WindowManager.LayoutParams(
            cardWidth,
            cardHeight,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(56)
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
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
        inputField?.let { field ->
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.hideSoftInputFromWindow(field.windowToken, 0)
        }
        val v = panelView ?: return
        panelView = null
        messagesContainer = null
        messagesScrollView = null
        lastAssistantTextView = null
        inputField = null
        sendBtnView = null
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
