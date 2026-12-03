package io.esphub.app

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 文件选择 + 系统分享：io.esphub.app/files。
 * 自研实现，替代 file_picker / share_plus —— 后者的 Android 端经 jni/FFI，
 * 会连带要求下载整个 NDK，代价过大。
 */
class FilePickPlugin(
    private val activity: MainActivity,
    messenger: io.flutter.plugin.common.BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "io.esphub.app/files")
    private var pending: MethodChannel.Result? = null

    private val picker = activity.activityResultRegistry.register(
        "esphub.pick_documents",
        ActivityResultContracts.OpenMultipleDocuments(),
    ) { uris -> deliver(uris) }

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickFiles" -> {
                pending = result
                val mime = call.argument<String>("mime") ?: "*/*"
                picker.launch(arrayOf(mime))
            }
            "shareFile" -> {
                val path = call.argument<String>("path")
                val name = call.argument<String>("name") ?: "firmware.bin"
                if (path == null) {
                    result.error("bad", "path required", null)
                    return
                }
                try {
                    val file = java.io.File(path)
                    val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.fileprovider", file)
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "application/octet-stream"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    activity.startActivity(Intent.createChooser(send, name))
                    result.success(true)
                } catch (e: Exception) {
                    result.error("share", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun deliver(uris: List<Uri>?) {
        val r = pending
        pending = null
        if (r == null) return
        if (uris.isNullOrEmpty()) {
            r.success(emptyList<Map<String, Any?>>())
            return
        }
        val out = uris.map { uri ->
            var name = uri.lastPathSegment ?: "firmware.bin"
            try {
                activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                    val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (i >= 0 && c.moveToFirst()) name = c.getString(i) ?: name
                }
            } catch (_: Exception) {
            }
            val bytes = try {
                activity.contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: ByteArray(0)
            } catch (_: Exception) {
                ByteArray(0)
            }
            mapOf("name" to name, "bytes" to bytes)
        }
        r.success(out)
    }
}
