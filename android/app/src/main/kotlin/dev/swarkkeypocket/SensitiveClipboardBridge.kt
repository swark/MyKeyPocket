package dev.swarkkeypocket

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

internal class SensitiveClipboardBridge(activity: Activity, messenger: BinaryMessenger) {
    private companion object {
        const val TOKEN_KEY = "dev.mykeypocket.clipboard.TOKEN"

        // Activity recreation can replace the bridge while a paste is in progress.
        // All access is on the main thread. This record never contains clip text.
        var pending: PendingClip? = null
    }

    private data class PendingClip(val token: String, val expiresAt: Long, val timestamp: Long?)

    private val window = activity.window
    private val clipboard = activity.getSystemService(ClipboardManager::class.java)
    private val channel = MethodChannel(messenger, "dev.mykeypocket/sensitive_clipboard")
    private val main = Handler(Looper.getMainLooper())
    private val cleanup = Runnable { clearExpiredClip() }

    init {
        channel.setMethodCallHandler(::handle)
        if (window.decorView.hasWindowFocus()) onFocusGained()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "copy") {
            result.notImplemented()
            return
        }
        val args = call.arguments as? Map<*, *>
        val text = args?.get("text") as? String
        val expiry = (args?.get("expiryMilliseconds") as? Number)?.toLong()
        val manager = clipboard
        if (text == null || expiry == null || expiry !in 1L..Int.MAX_VALUE.toLong() ||
            manager == null
        ) {
            result.error("clipboard_unavailable", null, null)
            return
        }
        val token = UUID.randomUUID().toString()
        val expiresAt = SystemClock.elapsedRealtime() + expiry
        val clip = ClipData.newPlainText("MyKeyPocket", text)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
            putString(TOKEN_KEY, token)
        }
        try {
            manager.setPrimaryClip(clip)
        } catch (_: SecurityException) {
            result.error("clipboard_unavailable", null, null)
            return
        }
        val description = clipDescription()
        val timestamp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            description?.extras?.getString(TOKEN_KEY) == token
        ) description.timestamp else null
        pending = PendingClip(token, expiresAt, timestamp)
        onFocusGained()
        result.success(null)
    }

    fun onFocusGained() {
        main.removeCallbacks(cleanup)
        main.post(cleanup)
    }

    private fun clipDescription(): ClipDescription? = try {
        clipboard?.primaryClipDescription
    } catch (_: SecurityException) {
        null
    }

    private fun clearExpiredClip() {
        val expired = pending ?: return
        val remaining = expired.expiresAt - SystemClock.elapsedRealtime()
        if (remaining > 0) {
            main.postDelayed(cleanup, remaining)
            return
        }
        // Android 10+ can deny access while we lack input focus. Keep the
        // pending record in that case and try again on the next focus gain.
        if (!window.decorView.hasWindowFocus()) return
        val manager = clipboard ?: return
        val description = clipDescription() ?: return
        val replaced = description.extras?.getString(TOKEN_KEY) != expired.token ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                expired.timestamp != null && description.timestamp != expired.timestamp)
        if (!replaced) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    manager.clearPrimaryClip()
                } else {
                    manager.setPrimaryClip(ClipData.newPlainText("", ""))
                }
            } catch (_: SecurityException) {
                return
            }
        }
        pending = null
    }

    fun close() {
        main.removeCallbacks(cleanup)
        channel.setMethodCallHandler(null)
    }
}
