package com.baganpilgrimage.bagan_pilgrimage

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val videoChannelName = "bagan_pilgrimage/video"
    private val galleryChannelName = "bagan_pilgrimage/gallery"
    private val pickGalleryCode = 9401
    private var pendingGallery: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, videoChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "encodeFrames") {
                    val framesDir = call.argument<String>("framesDir").orEmpty()
                    val output = call.argument<String>("output").orEmpty()
                    val fps = call.argument<Number>("fps")?.toInt() ?: 12
                    val width = call.argument<Number>("width")?.toInt() ?: 720
                    val height = call.argument<Number>("height")?.toInt() ?: 1280
                    if (framesDir.isEmpty() || output.isEmpty()) {
                        result.error("bad_args", "Missing encode paths", null)
                        return@setMethodCallHandler
                    }
                    // Encoding paces frames in real time; keep it off
                    // the UI thread.
                    Thread {
                        try {
                            RecapVideoEncoder.encode(framesDir, output, fps, width, height)
                            runOnUiThread { result.success(output) }
                        } catch (error: Exception) {
                            runOnUiThread {
                                result.error("encode_failed", error.message, null)
                            }
                        }
                    }.start()
                    return@setMethodCallHandler
                }
                if (call.method != "trim") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val input = call.argument<String>("input").orEmpty()
                val output = call.argument<String>("output").orEmpty()
                val startMs = (call.argument<Number>("startMs")?.toLong() ?: 0L)
                val endMs = (call.argument<Number>("endMs")?.toLong() ?: 0L)
                if (input.isEmpty() || output.isEmpty()) {
                    result.error("bad_args", "Missing video paths", null)
                    return@setMethodCallHandler
                }
                try {
                    VideoTrim.trim(input, output, startMs, endMs)
                    result.success(output)
                } catch (error: Exception) {
                    result.error("trim_failed", error.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, galleryChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingGallery != null) {
                    result.error("busy", "Gallery is already open", null)
                    return@setMethodCallHandler
                }
                pendingGallery = result
                val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*"))
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                @Suppress("DEPRECATION")
                startActivityForResult(Intent.createChooser(intent, "Story ရွေးပါ"), pickGalleryCode)
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickGalleryCode) return
        val reply = pendingGallery
        pendingGallery = null
        if (reply == null) return
        if (resultCode != Activity.RESULT_OK) {
            reply.success(null)
            return
        }
        val uri = data?.data
        if (uri == null) {
            reply.success(null)
            return
        }
        // Copy/compress off the UI thread: decoding + scaling +
        // JPEG-encoding a full-size photo in onActivityResult froze
        // the app for seconds (looked like the pick did nothing).
        Thread {
            try {
                val picked = copyGalleryUri(uri)
                runOnUiThread { reply.success(picked) }
            } catch (error: Exception) {
                runOnUiThread { reply.error("pick_failed", error.message, null) }
            }
        }.start()
    }

    private fun copyGalleryUri(uri: Uri): Map<String, Any> {
        val mime = contentResolver.getType(uri).orEmpty().lowercase()
        val name = displayName(uri).lowercase()
        val isVideo = mime.startsWith("video/") ||
            name.endsWith(".mp4") ||
            name.endsWith(".mov") ||
            name.endsWith(".m4v") ||
            name.endsWith(".webm") ||
            name.endsWith(".3gp") ||
            name.endsWith(".mkv")
        val dest = File(cacheDir, "story_pick_${System.currentTimeMillis()}${if (isVideo) ".mp4" else ".jpg"}")
        if (isVideo) {
            contentResolver.openInputStream(uri)?.use { input ->
                dest.outputStream().use { output -> input.copyTo(output) }
            } ?: error("Gallery file ဖတ်မရပါ")
        } else {
            // Compress/resize client-side before upload: the gallery
            // picker used to copy the full-size original, so story
            // uploads (and friends opening them) were slow. Max
            // 1600px long edge, JPEG 80, EXIF rotation applied.
            compressImage(uri, dest)
        }
        return mapOf("path" to dest.absolutePath, "isVideo" to isVideo)
    }

    private fun compressImage(uri: Uri, dest: File) {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, bounds)
        } ?: error("Gallery file ဖတ်မရပါ")
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= 1600 ||
            bounds.outHeight / (sample * 2) >= 1600
        ) {
            sample *= 2
        }
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, options)
        }
        if (decoded == null) {
            // Format BitmapFactory cannot decode (e.g. some HEIC):
            // fall back to copying the original instead of failing
            // the whole pick silently.
            contentResolver.openInputStream(uri)?.use { input ->
                dest.outputStream().use { output -> input.copyTo(output) }
            } ?: error("Gallery file ဖတ်မရပါ")
            return
        }
        var bitmap = decoded
        val longEdge = maxOf(bitmap.width, bitmap.height)
        if (longEdge > 1600) {
            val scale = 1600f / longEdge
            bitmap = Bitmap.createScaledBitmap(
                bitmap,
                (bitmap.width * scale).toInt().coerceAtLeast(1),
                (bitmap.height * scale).toInt().coerceAtLeast(1),
                true,
            )
        }
        val rotation = try {
            contentResolver.openInputStream(uri)?.use { input ->
                when (ExifInterface(input).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL,
                )) {
                    ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                    ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                    ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                    else -> 0f
                }
            } ?: 0f
        } catch (error: Exception) {
            0f
        }
        if (rotation != 0f) {
            val matrix = Matrix().apply { postRotate(rotation) }
            bitmap = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        }
        dest.outputStream().use { output ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, 80, output)
        }
    }

    private fun displayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (index >= 0 && cursor.moveToFirst()) {
                return cursor.getString(index).orEmpty()
            }
        }
        return uri.lastPathSegment.orEmpty()
    }

}
