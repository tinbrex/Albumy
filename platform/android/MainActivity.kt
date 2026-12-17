package com.tinbrex.albumy

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val requestCode = 7041
    private var pending: MethodChannel.Result? = null
    private var source: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "albumy/file_export")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveZip") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pending != null) {
                    result.error("BUSY", "다른 저장 작업이 진행 중입니다.", null)
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                val name = call.argument<String>("name")
                if (path == null || name == null) {
                    result.error("INVALID", "파일 정보가 없습니다.", null)
                    return@setMethodCallHandler
                }
                val file = File(path)
                // Only the app's own exported ZIP files may be copied by this channel.
                val ownDir = File(getDir("flutter", MODE_PRIVATE), "albumy_exports")
                val canonical = try { file.canonicalFile } catch (_: Exception) { null }
                val allowed = try {
                    canonical != null && canonical.parentFile == ownDir.canonicalFile
                } catch (_: Exception) { false }
                if (!allowed || canonical == null || !canonical.isFile || !canonical.name.endsWith(".zip")) {
                    result.error("INVALID", "내보내기 파일을 찾을 수 없습니다.", null)
                    return@setMethodCallHandler
                }
                pending = result
                source = canonical
                try {
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/zip"
                        putExtra(Intent.EXTRA_TITLE, canonical.name)
                    }
                    startActivityForResult(intent, requestCode)
                } catch (e: Exception) {
                    pending = null
                    source = null
                    result.error("OPEN", e.message, null)
                }
            }
    }

    // The platform Storage Access Framework handles destination permissions and
    // works with Downloads, USB drives and available document providers.
    @Deprecated("Uses the activity result bridge for the document picker.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != this.requestCode) return
        val result = pending ?: return
        val file = source
        pending = null
        source = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || file == null) {
            result.success(false)
            return
        }
        Thread {
            try {
                val output = contentResolver.openOutputStream(uri, "w")
                    ?: throw IllegalStateException("저장 위치를 열 수 없습니다.")
                output.use { out -> file.inputStream().use { input -> input.copyTo(out) }; out.flush() }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                // Remove the incomplete, newly-created destination when supported.
                try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                runOnUiThread { result.error("COPY", e.message, null) }
            }
        }.start()
    }
}
