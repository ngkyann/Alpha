package com.ngkyann.alpha

import android.Manifest
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.io.ByteArrayOutputStream
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val OVERLAY_CHANNEL = "alpha/overlay"
        private const val WAKE_CHANNEL = "alpha/wakeword"
        private const val CLIPBOARD_CHANNEL = "alpha/clipboard"
        private const val REQ_RECORD_AUDIO = 4202
        private const val MAX_CLIPBOARD_IMAGE_BYTES = 10 * 1024 * 1024
    }

    private var overlayChannel: MethodChannel? = null
    private var pendingMicResult: MethodChannel.Result? = null
    private var pendingBubbleLaunch: Map<String, Any?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureLaunchIntent(intent)

        val oChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL)
        overlayChannel = oChannel
        AlphaOverlayService.onSendPromptListener = { prompt, convId, isTemp ->
            runOnUiThread {
                oChannel.invokeMethod(
                    "onOverlaySendMessage",
                    mapOf(
                        "prompt" to prompt,
                        "conversationId" to convId,
                        "isTempChat" to isTemp,
                    ),
                )
            }
        }
        AlphaOverlayService.onHoldDisabledListener = {
            runOnUiThread {
                oChannel.invokeMethod("onOverlayHoldDisabled", null)
            }
        }
        oChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasOverlayPermission" -> {
                    val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(granted)
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(settingsIntent)
                        result.success(false)
                    } else {
                        result.success(true)
                    }
                }
                "show" -> {
                    val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
                    if (!granted) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(settingsIntent)
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val convId = call.argument<String>("conversationId")
                    val isTemp = call.argument<Boolean>("isTempChat") ?: (convId.isNullOrBlank())
                    val isVi = call.argument<Boolean>("isVi") ?: true
                    val title = call.argument<String>("title")
                        ?: if (isTemp) {
                            if (isVi) "Chat tạm (24h)" else "Temp Chat (24h)"
                        } else {
                            "Alpha"
                        }
                    val tuckSec = call.argument<Int>("autoTuckSeconds") ?: 5
                    val minimize = call.argument<Boolean>("minimizeApp") ?: true

                    val svcIntent = Intent(this, AlphaOverlayService::class.java).apply {
                        action = AlphaOverlayService.ACTION_SHOW
                        putExtra(AlphaOverlayService.EXTRA_CONVERSATION_ID, convId)
                        putExtra(AlphaOverlayService.EXTRA_IS_TEMP, isTemp)
                        putExtra(AlphaOverlayService.EXTRA_IS_VI, isVi)
                        putExtra(AlphaOverlayService.EXTRA_TITLE, title)
                        putExtra(AlphaOverlayService.EXTRA_AUTO_TUCK_SECONDS, tuckSec)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(svcIntent)
                    } else {
                        startService(svcIntent)
                    }
                    if (minimize) {
                        moveTaskToBack(true)
                    }
                    result.success(true)
                }
                "hide" -> {
                    val svcIntent = Intent(this, AlphaOverlayService::class.java).apply {
                        action = AlphaOverlayService.ACTION_HIDE
                    }
                    stopService(svcIntent)
                    result.success(true)
                }
                "consumePendingLaunch" -> {
                    val payload = pendingBubbleLaunch
                    pendingBubbleLaunch = null
                    result.success(payload)
                }
                "updateOverlayReply" -> {
                    val text = call.argument<String>("text") ?: ""
                    val isDone = call.argument<Boolean>("isDone") ?: true
                    val isError = call.argument<Boolean>("isError") ?: false
                    AlphaOverlayService.pushReply(text, isDone, isError)
                    result.success(true)
                }
                "openAppSettings" -> {
                    openAppDetailsSettings()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CLIPBOARD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getClipboardImage" -> result.success(readClipboardImage())
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WAKE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasMicPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.RECORD_AUDIO,
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                }
                "requestMicPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.RECORD_AUDIO,
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success("granted")
                        return@setMethodCallHandler
                    }
                    if (pendingMicResult != null) {
                        result.success("denied")
                        return@setMethodCallHandler
                    }
                    pendingMicResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        REQ_RECORD_AUDIO,
                    )
                }
                "openMicSettings" -> {
                    openAppDetailsSettings()
                    result.success(true)
                }
                "status" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.RECORD_AUDIO,
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(if (granted) "model_not_bundled" else "permission_denied")
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        AlphaOverlayService.onSendPromptListener = null
        AlphaOverlayService.onHoldDisabledListener = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = captureLaunchIntent(intent)
        if (payload != null) {
            overlayChannel?.invokeMethod("onOpenFromBubble", payload)
            pendingBubbleLaunch = null
        }
    }

    private fun captureLaunchIntent(intent: Intent?): Map<String, Any?>? {
        if (intent?.getBooleanExtra(AlphaOverlayService.EXTRA_LAUNCH_FROM_BUBBLE, false) != true) {
            return null
        }
        val convId = intent.getStringExtra(AlphaOverlayService.EXTRA_CONVERSATION_ID)
        val isTemp = intent.getBooleanExtra(AlphaOverlayService.EXTRA_IS_TEMP, convId.isNullOrBlank())
        val map = mapOf(
            "conversationId" to convId,
            "isTempChat" to isTemp,
        )
        pendingBubbleLaunch = map
        intent.removeExtra(AlphaOverlayService.EXTRA_LAUNCH_FROM_BUBBLE)
        return map
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQ_RECORD_AUDIO) return
        val cb = pendingMicResult ?: return
        pendingMicResult = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            cb.success("granted")
            return
        }
        val shouldShowRationale = ActivityCompat.shouldShowRequestPermissionRationale(
            this,
            Manifest.permission.RECORD_AUDIO,
        )
        if (!shouldShowRationale) {
            cb.success("permanently_denied")
        } else {
            cb.success("denied")
        }
    }

    private fun readClipboardImage(): Map<String, Any>? {
        return try {
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            val clip = clipboard.primaryClip ?: return null
            if (clip.itemCount <= 0) return null
            val uri = clip.getItemAt(0).uri ?: return null
            val mime = contentResolver.getType(uri)?.lowercase() ?: return null
            if (!mime.startsWith("image/")) return null

            val input = contentResolver.openInputStream(uri) ?: return null
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(16 * 1024)
            var total = 0
            input.use { stream ->
                while (true) {
                    val read = stream.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_CLIPBOARD_IMAGE_BYTES) return null
                    out.write(buffer, 0, read)
                }
            }
            val bytes = out.toByteArray()
            if (bytes.isEmpty()) return null
            val ext = when (mime) {
                "image/jpeg", "image/jpg" -> "jpg"
                "image/webp" -> "webp"
                "image/gif" -> "gif"
                "image/bmp" -> "bmp"
                else -> "png"
            }
            mapOf(
                "bytes" to bytes,
                "name" to "paste_${System.currentTimeMillis()}.$ext",
                "mimeType" to mime,
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun openAppDetailsSettings() {
        val settingsIntent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName"),
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(settingsIntent)
    }
}
