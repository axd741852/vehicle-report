package com.dsh.vehicle_report

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channel = "vehicle_report/save"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            if (call.method == "saveImage") {
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("name") ?: "車輛回報.jpg"
                if (bytes == null) {
                    result.success(null)
                } else {
                    try {
                        result.success(saveImage(bytes, name))
                    } catch (e: Exception) {
                        result.success(null)
                    }
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun saveImage(bytes: ByteArray, name: String): String? {
        val relative = "Download/車輛回報"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
                put(MediaStore.MediaColumns.RELATIVE_PATH, relative)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return null
            val stream = contentResolver.openOutputStream(uri) ?: return null
            stream.use { it.write(bytes) }
            return "$relative/$name"
        }
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            "車輛回報",
        )
        if (!dir.exists()) dir.mkdirs()
        val out = File(dir, name)
        FileOutputStream(out).use { it.write(bytes) }
        return out.absolutePath
    }
}
