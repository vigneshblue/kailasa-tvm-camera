package com.kailasa.kailasa_tvm_camera

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.media.ExifInterface
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    // Full size photos take a moment, so they are handled off the UI thread.
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kailasa/gallery")
            .setMethodCallHandler { call, result ->
                worker.execute {
                    try {
                        val value: Any = when (call.method) {
                            "size" -> size(call.argument("photo")!!)
                            "stamp" -> stamp(call)
                            "delete" -> delete(call.argument("name")!!)
                            else -> {
                                runOnUiThread { result.notImplemented() }
                                return@execute
                            }
                        }
                        runOnUiThread { result.success(value) }
                    } catch (e: Throwable) {
                        // Includes running out of memory.
                        runOnUiThread { result.error("photo_failed", e.toString(), null) }
                    }
                }
            }
    }

    // Width and height as the photo is shown, after the camera's rotation.
    private fun size(photo: ByteArray): List<Int> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(photo, 0, photo.size, bounds)
        val orientation = ExifInterface(ByteArrayInputStream(photo))
            .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        val sideways = orientation >= ExifInterface.ORIENTATION_TRANSPOSE
        return if (sideways) {
            listOf(bounds.outHeight, bounds.outWidth)
        } else {
            listOf(bounds.outWidth, bounds.outHeight)
        }
    }

    private fun stamp(call: MethodCall): ByteArray {
        val photo = call.argument<ByteArray>("photo")!!
        val overlayBytes = call.argument<ByteArray>("overlay")!!
        // ImageDecoder applies the rotation and keeps the colour space and,
        // on Android 14 and newer, the HDR gain map.
        val source = ImageDecoder.createSource(ByteBuffer.wrap(photo))
        val bitmap = ImageDecoder.decodeBitmap(source) { decoder, _, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.isMutableRequired = true
        }
        val overlay = BitmapFactory.decodeByteArray(overlayBytes, 0, overlayBytes.size)
        Canvas(bitmap).drawBitmap(overlay, 0f, call.argument<Int>("top")!!.toFloat(), null)
        overlay.recycle()

        val file = File.createTempFile("stamp", ".jpg", cacheDir)
        try {
            file.outputStream().use {
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, 97, it))
            }
            bitmap.recycle()
            val exif = ExifInterface(file.path)
            call.argument<Map<String, String>>("tags")!!.forEach { (tag, value) ->
                exif.setAttribute(tag, value)
            }
            exif.saveAttributes()
            return file.readBytes()
        } finally {
            file.delete()
        }
    }

    // Without storage permission, Android only lets an app delete the photos it
    // saved itself.
    private fun delete(name: String): Int = contentResolver.delete(
        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
        "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND " +
            "${MediaStore.MediaColumns.RELATIVE_PATH} = ?",
        arrayOf("$name.jpg", "Pictures/Kailasa TVM/")
    )
}
