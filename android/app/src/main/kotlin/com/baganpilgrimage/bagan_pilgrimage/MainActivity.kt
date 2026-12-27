package com.baganpilgrimage.bagan_pilgrimage

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "bagan_pilgrimage/page_studio"
    private val videoChannelName = "bagan_pilgrimage/video"
    private val galleryChannelName = "bagan_pilgrimage/gallery"
    private val pagesPackage = "com.travelnote.page_studio"
    private val pickGalleryCode = 9401
    private var pendingGallery: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "openPageStudio") {
                    @Suppress("UNCHECKED_CAST")
                    val extras = call.arguments as? Map<String, Any?> ?: emptyMap()
                    result.success(openPageStudio(extras))
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, videoChannelName)
            .setMethodCallHandler { call, result ->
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
        try {
            reply.success(copyGalleryUri(uri))
        } catch (error: Exception) {
            reply.error("pick_failed", error.message, null)
        }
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
        contentResolver.openInputStream(uri)?.use { input ->
            dest.outputStream().use { output -> input.copyTo(output) }
        } ?: error("Gallery file ဖတ်မရပါ")
        return mapOf("path" to dest.absolutePath, "isVideo" to isVideo)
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

    private fun openPageStudio(extras: Map<String, Any?>): String {
        val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse("travelnotepages://open")).apply {
            setPackage(pagesPackage)
            fillSession(this, extras)
        }
        return try {
            startActivity(viewIntent)
            "opened"
        } catch (_: Exception) {
            val launch = packageManager.getLaunchIntentForPackage(pagesPackage) ?: return "missing"
            fillSession(launch, extras)
            try {
                startActivity(launch)
                "opened"
            } catch (_: Exception) {
                "missing"
            }
        }
    }

    private fun fillSession(intent: Intent, extras: Map<String, Any?>) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        extras["token"]?.toString()?.takeIf { it.isNotEmpty() }?.let {
            intent.putExtra("auth_token", it)
        }
        extras["email"]?.toString()?.let { intent.putExtra("auth_email", it) }
        extras["name"]?.toString()?.let { intent.putExtra("auth_name", it) }
        extras["userId"]?.toString()?.let { intent.putExtra("auth_user_id", it) }
        extras["provider"]?.toString()?.let { intent.putExtra("auth_provider", it) }
        extras["apiBaseUrl"]?.toString()?.let { intent.putExtra("api_base_url", it) }
        extras["pageId"]?.toString()?.takeIf { it.isNotEmpty() }?.let {
            intent.putExtra("page_id", it)
        }
    }
}
