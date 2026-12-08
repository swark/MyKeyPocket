package dev.swarkkeypocket

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Intent
import android.os.Bundle
import android.os.PersistableBundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var vaultFiles: VaultFilesBridge? = null
    private var sensitiveClipboard: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        vaultFiles = VaultFilesBridge(this, messenger)
        sensitiveClipboard = MethodChannel(messenger, "dev.mykeypocket/sensitive_clipboard")
            .apply {
                setMethodCallHandler { call, result ->
                    if (call.method != "copy") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    val text = (call.arguments as? Map<*, *>)?.get("text") as? String
                    val clipboard = getSystemService(ClipboardManager::class.java)
                    if (text == null || clipboard == null) {
                        result.error("clipboard_unavailable", null, null)
                        return@setMethodCallHandler
                    }
                    val clip = ClipData.newPlainText("MyKeyPocket", text)
                    clip.description.extras = PersistableBundle().apply {
                        putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                    }
                    clipboard.setPrimaryClip(clip)
                    result.success(null)
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        vaultFiles?.close()
        vaultFiles = null
        sensitiveClipboard?.setMethodCallHandler(null)
        sensitiveClipboard = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("FlutterActivity forwards Android's legacy activity result callback.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (vaultFiles?.onActivityResult(requestCode, resultCode, data) != true) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
}
