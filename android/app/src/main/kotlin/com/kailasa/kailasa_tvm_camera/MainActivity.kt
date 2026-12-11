package com.kailasa.kailasa_tvm_camera

import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kailasa/gallery")
            .setMethodCallHandler { call, result ->
                val name = call.argument<String>("name")
                if (call.method != "delete" || name == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    // Without storage permission, Android only lets an app
                    // delete the photos it saved itself.
                    val deleted = contentResolver.delete(
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                        "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND " +
                            "${MediaStore.MediaColumns.RELATIVE_PATH} = ?",
                        arrayOf("$name.jpg", "Pictures/Kailasa TVM/")
                    )
                    result.success(deleted)
                } catch (e: Exception) {
                    result.error("delete_failed", e.message, null)
                }
            }
    }
}
