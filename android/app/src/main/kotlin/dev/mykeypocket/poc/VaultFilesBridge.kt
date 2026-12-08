package dev.mykeypocket.poc

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/** The system picker grants access only to the document the user chooses. */
internal class VaultFilesBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private companion object {
        const val CHANNEL = "dev.mykeypocket/vault_files"
        const val REQUEST_DOCUMENT = 7041
        const val MAX_BYTES = 16 * 1024 * 1024
        val exportName = Regex("""mykeypocket-[0-9]{8}\.mkpvault""")
    }

    private data class Selection(val result: MethodChannel.Result, val exportBytes: ByteArray?)

    private val channel = MethodChannel(messenger, CHANNEL)
    private val worker = Executors.newSingleThreadExecutor()
    // Both fields are accessed on the main thread.
    private var selection: Selection? = null
    private var transferring = false

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getVaultDirectory" -> {
                try {
                    val directory = File(activity.noBackupFilesDir, "MyKeyPocket")
                    if (!directory.mkdirs() && !directory.isDirectory) {
                        throw IOException("Vault directory unavailable")
                    }
                    result.success(directory.absolutePath)
                } catch (_: Exception) {
                    result.error("file_error", null, null)
                }
            }
            "exportVault" -> {
                val arguments = call.arguments as? Map<*, *>
                val bytes = arguments?.get("bytes") as? ByteArray
                val filename = arguments?.get("fileName") as? String
                if (bytes == null || bytes.isEmpty() || bytes.size > MAX_BYTES ||
                    filename == null || !exportName.matches(filename)
                ) {
                    result.error("file_error", null, null)
                    return
                }
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, filename)
                }
                choose(intent, Selection(result, bytes))
            }
            "importVault" -> {
                // Providers may report different MIME types for .mkpvault. Dart
                // checks the format and authenticates the contents before saving.
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                }
                choose(intent, Selection(result, null))
            }
            else -> result.notImplemented()
        }
    }

    @Suppress("DEPRECATION") // FlutterActivity receives the matching activity result.
    private fun choose(intent: Intent, request: Selection) {
        if (selection != null) {
            request.result.error("busy", null, null)
            return
        }
        selection = request
        try {
            activity.startActivityForResult(intent, REQUEST_DOCUMENT)
        } catch (_: Exception) {
            selection = null
            request.result.error("file_error", null, null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_DOCUMENT) return false
        val request = selection ?: return true
        if (transferring) return true
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK) {
            selection = null
            request.result.success(if (request.exportBytes == null) null else false)
            return true
        }
        if (uri == null || uri.scheme != ContentResolver.SCHEME_CONTENT) {
            selection = null
            request.result.error("file_error", null, null)
            return true
        }
        transferring = true
        worker.execute {
            val outcome = runCatching {
                val resolver = activity.contentResolver
                val bytes = request.exportBytes
                if (bytes == null) {
                    resolver.openInputStream(uri)?.use { input ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val count = input.read(buffer, 0, minOf(buffer.size, MAX_BYTES + 1 - output.size()))
                            if (count == -1) break
                            if (count > MAX_BYTES - output.size()) throw IOException("Vault file too large")
                            output.write(buffer, 0, count)
                        }
                        output.toByteArray()
                    } ?: throw IOException("Unable to open document")
                } else {
                    resolver.openOutputStream(uri)?.use { it.write(bytes) }
                        ?: throw IOException("Unable to open document")
                    true
                }
            }
            activity.runOnUiThread {
                if (selection === request) {
                    transferring = false
                    selection = null
                    outcome.fold(request.result::success) {
                        request.result.error("file_error", null, null)
                    }
                }
            }
        }
        return true
    }

    fun close() {
        channel.setMethodCallHandler(null)
        val request = selection
        selection = null
        request?.result?.error("unavailable", null, null)
        worker.shutdownNow()
    }
}
