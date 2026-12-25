package com.novaplayer.app

import android.Manifest
import android.app.PictureInPictureParams
import android.content.ContentUris
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Rational
import android.util.Size
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var permResult: MethodChannel.Result? = null
    private var pickResult: MethodChannel.Result? = null
    private var pendingIntentUri: String? = null
    private var deleteDone: ((Int) -> Unit)? = null
    private var deleteAlready = 0
    private var deletePending = 0
    private var biometricResult: MethodChannel.Result? = null
    private var notifPermResult: MethodChannel.Result? = null
    private var pendingNotifAction: Map<String, Any?>? = null
    private var mediaObserver: ContentObserver? = null
    private val observerHandler = Handler(Looper.getMainLooper())
    private var observerCheckScheduled = false
    @Volatile private var lastAutoCheckMs = 0L

    private fun mediaPermission(): String =
        if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_VIDEO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    private fun hasPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, mediaPermission()) == PackageManager.PERMISSION_GRANTED

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) pendingIntentUri = intent.data?.toString()
        captureNotificationIntent(intent)
    }

    private fun captureNotificationIntent(intent: Intent?) {
        val action = intent?.getStringExtra(NovaNotifications.EXTRA_ACTION) ?: return
        pendingNotifAction = mapOf(
            "action" to action,
            "id" to intent.getLongExtra(NovaNotifications.EXTRA_VIDEO_ID, -1L),
        )
        // Consume the extras so a configuration change does not replay them.
        intent.removeExtra(NovaNotifications.EXTRA_ACTION)
        intent.removeExtra(NovaNotifications.EXTRA_VIDEO_ID)
    }

    override fun onResume() {
        super.onResume()
        NovaNotifications.appInForeground = true
        registerMediaObserver()
        autoCheckNewVideos()
    }

    override fun onPause() {
        NovaNotifications.appInForeground = false
        // Flush notifications that were held back by "only when closed".
        thread { NovaNotifications.tryFlush(applicationContext) }
        super.onPause()
    }

    override fun onDestroy() {
        unregisterMediaObserver()
        super.onDestroy()
    }

    /**
     * While the app process is alive, watch the MediaStore video collection
     * so additions are caught within seconds (debounced), instead of
     * waiting for the next periodic worker run. Dedupe happens inside
     * NovaNotifications.check via the known-ID set.
     */
    private fun registerMediaObserver() {
        if (mediaObserver != null) return
        val observer = object : ContentObserver(observerHandler) {
            override fun onChange(selfChange: Boolean, uri: android.net.Uri?) {
                synchronized(this@MainActivity) {
                    if (observerCheckScheduled) return
                    observerCheckScheduled = true
                }
                observerHandler.postDelayed({
                    synchronized(this@MainActivity) {
                        observerCheckScheduled = false
                    }
                    autoCheckNewVideos()
                }, 3000)
            }
        }
        try {
            contentResolver.registerContentObserver(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI, true, observer)
            mediaObserver = observer
        } catch (_: Exception) {}
    }

    private fun unregisterMediaObserver() {
        mediaObserver?.let {
            try { contentResolver.unregisterContentObserver(it) } catch (_: Exception) {}
        }
        mediaObserver = null
    }

    private fun autoCheckNewVideos() {
        val now = System.currentTimeMillis()
        if (now - lastAutoCheckMs < 5000) return
        lastAutoCheckMs = now
        thread { NovaNotifications.check(applicationContext) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (intent?.action == Intent.ACTION_VIEW) pendingIntentUri = intent.data?.toString()
        captureNotificationIntent(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nova/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasPermission())
                    "requestPermission" -> {
                        if (hasPermission()) result.success(true)
                        else {
                            permResult = result
                            ActivityCompat.requestPermissions(this, arrayOf(mediaPermission()), 1001)
                        }
                    }
                    "openAppSettings" -> {
                        val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null))
                        startActivity(i); result.success(true)
                    }
                    "pendingIntentUri" -> { result.success(pendingIntentUri); pendingIntentUri = null }
                    "queryVideos" -> thread {
                        try {
                            val list = queryVideos()
                            runOnUiThread { result.success(list) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("QUERY", e.message, null) }
                        }
                    }
                    "thumbnail" -> {
                        val id = (call.argument<Number>("id"))?.toLong() ?: -1L
                        thread {
                            val path = makeThumbnail(id)
                            runOnUiThread { result.success(path) }
                        }
                    }
                    "pickFile" -> {
                        val mimes = call.argument<List<String>>("mimes") ?: listOf("*/*")
                        pickResult = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (mimes.size == 1) mimes[0] else "*/*"
                            if (mimes.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, mimes.toTypedArray())
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        }
                        try { startActivityForResult(i, 1002) }
                        catch (e: Exception) { pickResult = null; result.error("PICK", e.message, null) }
                    }
                    "readText" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        thread {
                            try {
                                val text = contentResolver.openInputStream(uri)?.bufferedReader()?.readText()
                                runOnUiThread { result.success(text) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("READ", e.message, null) }
                            }
                        }
                    }
                    "sidecarSubtitle" -> {
                        val path = call.argument<String>("path") ?: ""
                        thread {
                            var found: Map<String, String>? = null
                            if (path.isNotEmpty()) {
                                val base = path.substringBeforeLast('.')
                                for (ext in listOf("srt", "vtt", "SRT", "VTT")) {
                                    val f = File("$base.$ext")
                                    if (f.exists() && f.canRead()) {
                                        try {
                                            found = mapOf("name" to f.name, "content" to f.readText())
                                            break
                                        } catch (_: Exception) {}
                                    }
                                }
                            }
                            runOnUiThread { result.success(found) }
                        }
                    }
                    "deleteVideo" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        deleteVideosInternal(listOf(uri)) { n -> result.success(n > 0) }
                    }
                    "deleteVideos" -> {
                        val uris = (call.argument<List<String>>("uris") ?: emptyList())
                            .map { Uri.parse(it) }
                        deleteVideosInternal(uris) { n -> result.success(n) }
                    }
                    "setKeepScreenOn" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        if (on) window.addFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        result.success(true)
                    }
                    "biometricStatus" -> result.success(biometricStatus())
                    "authenticateBiometric" -> authenticateBiometric(
                        call.argument<String>("title") ?: "NOVA PLAYER",
                        call.argument<String>("subtitle") ?: "",
                        call.argument<String>("cancel") ?: "Cancel",
                        result)
                    "renameVideo" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        val name = call.argument<String>("name") ?: ""
                        thread {
                            try {
                                val values = ContentValues().apply {
                                    put(MediaStore.Video.Media.DISPLAY_NAME, name)
                                }
                                val n = contentResolver.update(uri, values, null, null)
                                runOnUiThread { result.success(n > 0) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("RENAME", e.message, null) }
                            }
                        }
                    }
                    "setBrightness" -> {
                        val v = call.argument<Double>("value") ?: -1.0
                        val lp = window.attributes
                        lp.screenBrightness = v.toFloat()
                        window.attributes = lp
                        result.success(true)
                    }
                    "getBrightness" -> {
                        var b = window.attributes.screenBrightness.toDouble()
                        if (b < 0) {
                            b = try {
                                Settings.System.getInt(contentResolver,
                                    Settings.System.SCREEN_BRIGHTNESS) / 255.0
                            } catch (_: Exception) { 0.5 }
                        }
                        result.success(b)
                    }
                    "getVolume" -> {
                        val am = getSystemService(AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).toDouble()
                        result.success(if (max > 0)
                            am.getStreamVolume(AudioManager.STREAM_MUSIC) / max else 0.5)
                    }
                    "setVolume" -> {
                        val v = (call.argument<Double>("value") ?: 0.5).coerceIn(0.0, 1.0)
                        val am = getSystemService(AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        am.setStreamVolume(AudioManager.STREAM_MUSIC,
                            Math.round(v * max).toInt(), 0)
                        result.success(true)
                    }
                    "enterPip" -> {
                        if (Build.VERSION.SDK_INT >= 26) {
                            try {
                                val w = call.argument<Int>("width") ?: 16
                                val h = call.argument<Int>("height") ?: 9
                                val params = PictureInPictureParams.Builder()
                                    .setAspectRatio(Rational(w.coerceAtLeast(1), h.coerceAtLeast(1)))
                                    .build()
                                result.success(enterPictureInPictureMode(params))
                            } catch (e: Exception) { result.success(false) }
                        } else result.success(false)
                    }
                    "isInPip" -> result.success(
                        if (Build.VERSION.SDK_INT >= 24) isInPictureInPictureMode else false)
                    "cacheSize" -> thread {
                        val dir = File(cacheDir, "thumbs")
                        var total = 0L
                        dir.listFiles()?.forEach { total += it.length() }
                        runOnUiThread { result.success(total) }
                    }
                    "clearCache" -> thread {
                        File(cacheDir, "thumbs").listFiles()?.forEach { it.delete() }
                        runOnUiThread { result.success(true) }
                    }
                    "storageInfo" -> {
                        try {
                            val stat = StatFs(Environment.getDataDirectory().path)
                            result.success(mapOf(
                                "total" to stat.totalBytes,
                                "available" to stat.availableBytes))
                        } catch (e: Exception) { result.success(null) }
                    }
                    "notifStatus" -> result.success(
                        NovaNotifications.status(applicationContext))
                    "requestNotifPermission" -> {
                        if (NovaNotifications.hasNotifPermission(this)) {
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= 33) {
                            notifPermResult = result
                            ActivityCompat.requestPermissions(this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                1004)
                        } else result.success(true)
                    }
                    "syncNotifSettings" -> {
                        @Suppress("UNCHECKED_CAST")
                        val settings = (call.arguments as? Map<String, Any?>)
                            ?: emptyMap()
                        NovaNotifications.sync(applicationContext, settings)
                        // Establish the baseline / catch up off the UI thread.
                        thread { NovaNotifications.check(applicationContext) }
                        result.success(true)
                    }
                    "checkNewVideos" -> thread {
                        val n = NovaNotifications.check(applicationContext)
                        runOnUiThread {
                            result.success(mapOf(
                                "newCount" to n.coerceAtLeast(0),
                                "mediaGranted" to (n >= 0),
                            ))
                        }
                    }
                    "resetNotifBaseline" -> thread {
                        NovaNotifications.resetBaseline(applicationContext)
                        runOnUiThread { result.success(true) }
                    }
                    "testNotification" -> result.success(
                        NovaNotifications.postTestNotification(applicationContext))
                    "pendingNotifAction" -> {
                        result.success(pendingNotifAction)
                        pendingNotifAction = null
                    }
                    "openNotifSettings" -> {
                        try {
                            val i = if (Build.VERSION.SDK_INT >= 26) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null))
                            }
                            startActivity(i)
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "openNotifChannelSettings" -> {
                        try {
                            NovaNotifications.ensureChannel(applicationContext)
                            val i = if (Build.VERSION.SDK_INT >= 26) {
                                Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                    .putExtra(Settings.EXTRA_CHANNEL_ID,
                                        NovaNotifications.CHANNEL_ID)
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null))
                            }
                            startActivity(i)
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "openBatterySettings" -> {
                        try {
                            startActivity(Intent(
                                Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        } catch (_: Exception) {
                            try {
                                startActivity(Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null)))
                            } catch (_: Exception) {}
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Deletes media, using the Android 11+ system consent dialog
     * (MediaStore.createDeleteRequest) for items this app does not own,
     * which scoped storage otherwise blocks.
     */
    private fun deleteVideosInternal(uris: List<Uri>, done: (Int) -> Unit) {
        thread {
            var deleted = 0
            val needConsent = mutableListOf<Uri>()
            for (uri in uris) {
                try {
                    if (contentResolver.delete(uri, null, null) > 0) deleted++
                } catch (_: SecurityException) {
                    needConsent.add(uri)
                } catch (_: Exception) {
                }
            }
            if (needConsent.isEmpty() || Build.VERSION.SDK_INT < 30) {
                runOnUiThread { done(deleted) }
            } else {
                runOnUiThread {
                    try {
                        val pendingIntent =
                            MediaStore.createDeleteRequest(contentResolver, needConsent)
                        deleteDone = done
                        deleteAlready = deleted
                        deletePending = needConsent.size
                        startIntentSenderForResult(
                            pendingIntent.intentSender, 1003, null, 0, 0, 0)
                    } catch (_: Exception) {
                        done(deleted)
                    }
                }
            }
        }
    }

    private fun biometricStatus(): String {
        if (Build.VERSION.SDK_INT < 28) return "unavailable"
        if (Build.VERSION.SDK_INT >= 29) {
            val manager = getSystemService(BiometricManager::class.java)
                ?: return "unavailable"
            val code = if (Build.VERSION.SDK_INT >= 30) {
                manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK)
            } else {
                @Suppress("DEPRECATION")
                manager.canAuthenticate()
            }
            return when (code) {
                BiometricManager.BIOMETRIC_SUCCESS -> "available"
                BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> "not_enrolled"
                BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE -> "no_hardware"
                else -> "unavailable"
            }
        }
        // API 28: no BiometricManager; approximate from hardware features.
        val hasFingerprint = packageManager.hasSystemFeature(
            PackageManager.FEATURE_FINGERPRINT)
        return if (hasFingerprint) "available" else "no_hardware"
    }

    private fun resolveBiometric(value: String) {
        val r = biometricResult
        biometricResult = null
        r?.success(value)
    }

    private fun authenticateBiometric(title: String, subtitle: String,
                                      cancelLabel: String,
                                      result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 28 || biometricStatus() != "available") {
            result.success("error")
            return
        }
        biometricResult = result
        try {
            val prompt = BiometricPrompt.Builder(this)
                .setTitle(title)
                .setSubtitle(subtitle)
                .setNegativeButton(cancelLabel, mainExecutor) { _, _ ->
                    resolveBiometric("cancelled")
                }
                .apply {
                    if (Build.VERSION.SDK_INT >= 30) {
                        setAllowedAuthenticators(
                            BiometricManager.Authenticators.BIOMETRIC_WEAK)
                    }
                }
                .build()
            prompt.authenticate(
                android.os.CancellationSignal(),
                mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(
                        authResult: BiometricPrompt.AuthenticationResult?) {
                        resolveBiometric("success")
                    }

                    override fun onAuthenticationError(errorCode: Int,
                                                       errString: CharSequence?) {
                        resolveBiometric(
                            if (errorCode ==
                                    BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED ||
                                errorCode ==
                                    BiometricPrompt.BIOMETRIC_ERROR_CANCELED)
                                "cancelled" else "error")
                    }
                    // onAuthenticationFailed: single attempt failed; the
                    // system prompt stays open, so do not resolve yet.
                })
        } catch (_: Exception) {
            resolveBiometric("error")
        }
    }

    private fun queryVideos(): List<Map<String, Any?>> {
        val collection = if (Build.VERSION.SDK_INT >= 29)
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        val cols = mutableListOf(
            MediaStore.Video.Media._ID,
            MediaStore.Video.Media.DISPLAY_NAME,
            MediaStore.Video.Media.DATA,
            MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.SIZE,
            MediaStore.Video.Media.DATE_ADDED,
            MediaStore.Video.Media.DATE_MODIFIED,
            MediaStore.Video.Media.BUCKET_DISPLAY_NAME,
            MediaStore.Video.Media.WIDTH,
            MediaStore.Video.Media.HEIGHT,
            MediaStore.Video.Media.MIME_TYPE
        )
        if (Build.VERSION.SDK_INT >= 29) cols.add(MediaStore.Video.Media.RELATIVE_PATH)
        val out = mutableListOf<Map<String, Any?>>()
        contentResolver.query(collection, cols.toTypedArray(), null, null,
            "${MediaStore.Video.Media.DATE_ADDED} DESC")?.use { c ->
            fun idx(name: String) = c.getColumnIndex(name)
            while (c.moveToNext()) {
                val id = c.getLong(idx(MediaStore.Video.Media._ID))
                val uri = ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id)
                val relIdx = if (Build.VERSION.SDK_INT >= 29)
                    idx(MediaStore.Video.Media.RELATIVE_PATH) else -1
                out.add(mapOf(
                    "id" to id,
                    "name" to (c.getString(idx(MediaStore.Video.Media.DISPLAY_NAME)) ?: "video_$id"),
                    "path" to c.getString(idx(MediaStore.Video.Media.DATA)),
                    "uri" to uri.toString(),
                    "duration" to c.getLong(idx(MediaStore.Video.Media.DURATION)),
                    "size" to c.getLong(idx(MediaStore.Video.Media.SIZE)),
                    "dateAdded" to c.getLong(idx(MediaStore.Video.Media.DATE_ADDED)),
                    "dateModified" to c.getLong(idx(MediaStore.Video.Media.DATE_MODIFIED)),
                    "folder" to (c.getString(idx(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)) ?: ""),
                    "width" to c.getInt(idx(MediaStore.Video.Media.WIDTH)),
                    "height" to c.getInt(idx(MediaStore.Video.Media.HEIGHT)),
                    "mime" to (c.getString(idx(MediaStore.Video.Media.MIME_TYPE)) ?: ""),
                    "relativePath" to if (relIdx >= 0) c.getString(relIdx) else null
                ))
            }
        }
        return out
    }

    private fun makeThumbnail(id: Long): String? {
        if (id < 0) return null
        val dir = File(cacheDir, "thumbs").apply { mkdirs() }
        val out = File(dir, "$id.jpg")
        if (out.exists() && out.length() > 0) return out.absolutePath
        return try {
            val uri = ContentUris.withAppendedId(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id)
            val bmp: Bitmap? = if (Build.VERSION.SDK_INT >= 29) {
                contentResolver.loadThumbnail(uri, Size(512, 288), null)
            } else {
                @Suppress("DEPRECATION")
                MediaStore.Video.Thumbnails.getThumbnail(contentResolver, id,
                    MediaStore.Video.Thumbnails.MINI_KIND, null)
            }
            if (bmp == null) null else {
                FileOutputStream(out).use { bmp.compress(Bitmap.CompressFormat.JPEG, 80, it) }
                out.absolutePath
            }
        } catch (_: Exception) { null }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>,
                                            grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1001) {
            permResult?.success(hasPermission()); permResult = null
        }
        if (requestCode == 1004) {
            notifPermResult?.success(
                NovaNotifications.hasNotifPermission(this))
            notifPermResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 1003) {
            val done = deleteDone
            deleteDone = null
            val total = deleteAlready +
                if (resultCode == RESULT_OK) deletePending else 0
            deleteAlready = 0
            deletePending = 0
            done?.invoke(total)
            return
        }
        if (requestCode == 1002) {
            val r = pickResult; pickResult = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) { r?.success(null); return }
            try {
                contentResolver.takePersistableUriPermission(
                    uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            } catch (_: Exception) {}
            var name = "file"
            try {
                contentResolver.query(uri, null, null, null, null)?.use { c ->
                    val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (i >= 0 && c.moveToFirst()) name = c.getString(i) ?: name
                }
            } catch (_: Exception) {}
            r?.success(mapOf("uri" to uri.toString(), "name" to name))
        }
    }
}
