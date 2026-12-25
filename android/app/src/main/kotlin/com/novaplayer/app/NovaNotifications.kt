package com.novaplayer.app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.concurrent.TimeUnit

/**
 * Advanced new-video notification system (v1.2.0).
 *
 * Detection is ID-diff based: a baseline of known MediaStore video IDs is
 * recorded when the feature is first enabled (so the existing library never
 * floods notifications), then periodic WorkManager checks, a MediaStore
 * ContentObserver while the app process is alive, and checks on app resume
 * all funnel into [check], which dedupes through the known-ID set.
 *
 * Hidden videos/folders and excluded folders are mirrored from Flutter into
 * native SharedPreferences and are never notified about (privacy).
 * Notifications are count-aware: 1 video by name, 2 by both names, 3+ as
 * "N new videos" with an inbox list. A single notification ID is reused so
 * repeated checks replace rather than stack.
 */
object NovaNotifications {
    const val CHANNEL_ID = "nova_new_videos"
    const val NOTIF_ID = 4201
    const val TEST_NOTIF_ID = 4202
    const val EXTRA_ACTION = "nova_notif_action"
    const val EXTRA_VIDEO_ID = "nova_notif_video_id"
    const val ACTION_VIDEO = "video"
    const val ACTION_RECENT = "recent"

    private const val PREFS = "nova_notifications"
    private const val WORK_PERIODIC = "nova_new_videos_periodic"
    private const val WORK_QUIET_FLUSH = "nova_quiet_flush"
    private const val MAX_PENDING = 50

    /** Set by MainActivity lifecycle; used by "only when app closed". */
    @Volatile
    var appInForeground: Boolean = false

    private val lock = Any()

    data class VideoRow(
        val id: Long,
        val name: String,
        val folder: String,
        val durationMs: Long,
        val dateAdded: Long,
    ) {
        fun toJson(): JSONObject = JSONObject()
            .put("id", id).put("name", name).put("folder", folder)
            .put("durationMs", durationMs).put("dateAdded", dateAdded)

        companion object {
            fun fromJson(o: JSONObject) = VideoRow(
                o.optLong("id"), o.optString("name"), o.optString("folder"),
                o.optLong("durationMs"), o.optLong("dateAdded"),
            )
        }
    }

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun ar(ctx: Context): Boolean =
        prefs(ctx).getString("language", "ar") != "en"

    fun hasMediaPermission(ctx: Context): Boolean {
        val perm = if (Build.VERSION.SDK_INT >= 33)
            Manifest.permission.READ_MEDIA_VIDEO
        else Manifest.permission.READ_EXTERNAL_STORAGE
        return ContextCompat.checkSelfPermission(ctx, perm) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun hasNotifPermission(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return ContextCompat.checkSelfPermission(
            ctx, Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    // ------------------------------------------------------------------ sync

    /**
     * Mirrors settings + privacy lists from Flutter, (re)schedules the
     * periodic worker, and establishes the baseline on first enable.
     * Safe to call often; does no MediaStore work on the calling thread
     * except a quick baseline query when needed — call from a worker thread
     * or accept the small cost (baseline only happens once).
     */
    fun sync(ctx: Context, settings: Map<String, Any?>) {
        val p = prefs(ctx)
        val e = p.edit()
        e.putBoolean("enabled", settings["enabled"] as? Boolean ?: true)
        e.putBoolean("newVideos", settings["newVideos"] as? Boolean ?: true)
        e.putInt(
            "frequencyMinutes",
            (settings["frequencyMinutes"] as? Number)?.toInt() ?: 60,
        )
        e.putBoolean(
            "onlyWhenClosed", settings["onlyWhenClosed"] as? Boolean ?: true,
        )
        e.putBoolean("quietEnabled", settings["quietEnabled"] as? Boolean ?: false)
        e.putInt(
            "quietStartMinutes",
            (settings["quietStartMinutes"] as? Number)?.toInt() ?: 23 * 60,
        )
        e.putInt(
            "quietEndMinutes",
            (settings["quietEndMinutes"] as? Number)?.toInt() ?: 7 * 60,
        )
        e.putString("language", settings["language"] as? String ?: "ar")
        @Suppress("UNCHECKED_CAST")
        e.putStringSet(
            "hiddenKeys",
            ((settings["hiddenKeys"] as? List<*>) ?: emptyList<Any>())
                .map { it.toString() }.toSet(),
        )
        @Suppress("UNCHECKED_CAST")
        e.putStringSet(
            "hiddenFolders",
            ((settings["hiddenFolders"] as? List<*>) ?: emptyList<Any>())
                .map { it.toString() }.toSet(),
        )
        @Suppress("UNCHECKED_CAST")
        e.putStringSet(
            "excludedFolders",
            ((settings["excludedFolders"] as? List<*>) ?: emptyList<Any>())
                .map { it.toString() }.toSet(),
        )
        e.apply()
        ensureChannel(ctx)
        schedule(ctx)
        if (!p.getBoolean("enabled", true)) {
            // Master switch off: drop anything pending so it never fires late.
            p.edit().remove("pending").apply()
            NotificationManagerCompat.from(ctx).cancel(NOTIF_ID)
        }
    }

    fun schedule(ctx: Context) {
        val p = prefs(ctx)
        val wm = WorkManager.getInstance(ctx)
        val enabled = p.getBoolean("enabled", true) &&
            p.getBoolean("newVideos", true)
        val minutes = p.getInt("frequencyMinutes", 60)
        if (!enabled || minutes <= 0) {
            wm.cancelUniqueWork(WORK_PERIODIC)
            return
        }
        val request = PeriodicWorkRequestBuilder<NewVideoWorker>(
            minutes.coerceAtLeast(15).toLong(), TimeUnit.MINUTES,
        ).build()
        wm.enqueueUniquePeriodicWork(
            WORK_PERIODIC, ExistingPeriodicWorkPolicy.UPDATE, request,
        )
    }

    private fun scheduleQuietFlush(ctx: Context, delayMinutes: Int) {
        val request = OneTimeWorkRequestBuilder<NewVideoWorker>()
            .setInitialDelay(delayMinutes.coerceAtLeast(1).toLong(), TimeUnit.MINUTES)
            .build()
        WorkManager.getInstance(ctx).enqueueUniqueWork(
            WORK_QUIET_FLUSH, ExistingWorkPolicy.REPLACE, request,
        )
    }

    // --------------------------------------------------------------- queries

    private fun queryVideos(ctx: Context): List<VideoRow> {
        val collection = if (Build.VERSION.SDK_INT >= 29)
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        val cols = arrayOf(
            MediaStore.Video.Media._ID,
            MediaStore.Video.Media.DISPLAY_NAME,
            MediaStore.Video.Media.BUCKET_DISPLAY_NAME,
            MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.DATE_ADDED,
        )
        val out = mutableListOf<VideoRow>()
        ctx.contentResolver.query(
            collection, cols, null, null,
            "${MediaStore.Video.Media.DATE_ADDED} DESC",
        )?.use { c ->
            fun idx(name: String) = c.getColumnIndex(name)
            while (c.moveToNext()) {
                val id = c.getLong(idx(MediaStore.Video.Media._ID))
                out.add(
                    VideoRow(
                        id = id,
                        name = c.getString(idx(MediaStore.Video.Media.DISPLAY_NAME))
                            ?: "video_$id",
                        folder = c.getString(
                            idx(MediaStore.Video.Media.BUCKET_DISPLAY_NAME),
                        ) ?: "",
                        durationMs = c.getLong(idx(MediaStore.Video.Media.DURATION)),
                        dateAdded = c.getLong(idx(MediaStore.Video.Media.DATE_ADDED)),
                    ),
                )
            }
        }
        return out
    }

    private fun hiddenIds(p: SharedPreferences): Set<Long> {
        val out = mutableSetOf<Long>()
        for (key in p.getStringSet("hiddenKeys", emptySet()) ?: emptySet()) {
            val parts = key.split(":")
            if (parts.size >= 2 && parts[0] == "id") {
                parts[1].toLongOrNull()?.let { out.add(it) }
            }
        }
        return out
    }

    private fun isSuppressed(
        row: VideoRow,
        hiddenIds: Set<Long>,
        hiddenFolders: Set<String>,
        excludedFolders: Set<String>,
    ): Boolean =
        hiddenIds.contains(row.id) ||
            (row.folder.isNotEmpty() && hiddenFolders.contains(row.folder)) ||
            (row.folder.isNotEmpty() && excludedFolders.contains(row.folder))

    // ----------------------------------------------------------------- check

    /**
     * Runs one detection pass. Returns how many genuinely new (and not
     * suppressed) videos were found this pass, or -1 when media permission
     * is missing. First-ever pass only records the baseline and returns 0.
     */
    fun check(ctx: Context): Int = synchronized(lock) {
        val p = prefs(ctx)
        if (!p.getBoolean("enabled", true) ||
            !p.getBoolean("newVideos", true)
        ) {
            return 0
        }
        if (!hasMediaPermission(ctx)) return -1
        val rows = try {
            queryVideos(ctx)
        } catch (_: Exception) {
            return -1
        }
        val currentIds = rows.map { it.id }.toSet()
        if (!p.getBoolean("baselined", false)) {
            p.edit()
                .putStringSet("knownIds", currentIds.map { it.toString() }.toSet())
                .putBoolean("baselined", true)
                .putLong("lastCheckMs", System.currentTimeMillis())
                .apply()
            return 0
        }
        val known = (p.getStringSet("knownIds", emptySet()) ?: emptySet())
            .mapNotNull { it.toLongOrNull() }.toSet()
        val hIds = hiddenIds(p)
        val hFolders = p.getStringSet("hiddenFolders", emptySet()) ?: emptySet()
        val xFolders = p.getStringSet("excludedFolders", emptySet()) ?: emptySet()
        val fresh = rows.filter { row ->
            !known.contains(row.id) &&
                !isSuppressed(row, hIds, hFolders, xFolders)
        }
        // Known set becomes exactly the current library: prunes deleted IDs
        // and marks hidden/excluded additions as known so unhiding them
        // later never triggers a notification.
        p.edit()
            .putStringSet("knownIds", currentIds.map { it.toString() }.toSet())
            .putLong("lastCheckMs", System.currentTimeMillis())
            .apply()
        if (fresh.isNotEmpty()) {
            val pending = loadPending(p).toMutableList()
            val pendingIds = pending.map { it.id }.toSet()
            pending.addAll(fresh.filter { !pendingIds.contains(it.id) })
            savePending(p, pending.takeLast(MAX_PENDING))
        }
        tryFlush(ctx, p)
        return fresh.size
    }

    /** Re-baselines: everything currently on the device counts as known. */
    fun resetBaseline(ctx: Context) = synchronized(lock) {
        val p = prefs(ctx)
        if (!hasMediaPermission(ctx)) return
        val rows = try {
            queryVideos(ctx)
        } catch (_: Exception) {
            return
        }
        p.edit()
            .putStringSet("knownIds", rows.map { it.id.toString() }.toSet())
            .putBoolean("baselined", true)
            .putLong("lastCheckMs", System.currentTimeMillis())
            .remove("pending")
            .apply()
    }

    fun status(ctx: Context): Map<String, Any?> {
        val p = prefs(ctx)
        return mapOf(
            "permissionGranted" to hasNotifPermission(ctx),
            "mediaGranted" to hasMediaPermission(ctx),
            "baselined" to p.getBoolean("baselined", false),
            "knownCount" to (p.getStringSet("knownIds", emptySet())?.size ?: 0),
            "lastCheckMs" to p.getLong("lastCheckMs", 0L),
            "pendingCount" to loadPending(p).size,
        )
    }

    // ----------------------------------------------------------------- flush

    private fun loadPending(p: SharedPreferences): List<VideoRow> {
        val raw = p.getString("pending", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { VideoRow.fromJson(arr.getJSONObject(it)) }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun savePending(p: SharedPreferences, rows: List<VideoRow>) {
        if (rows.isEmpty()) {
            p.edit().remove("pending").apply()
            return
        }
        val arr = JSONArray()
        rows.forEach { arr.put(it.toJson()) }
        p.edit().putString("pending", arr.toString()).apply()
    }

    private fun nowMinutes(): Int {
        val cal = Calendar.getInstance()
        return cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
    }

    internal fun isQuietTime(now: Int, start: Int, end: Int): Boolean {
        if (start == end) return false
        return if (start < end) now in start until end
        else now >= start || now < end
    }

    private fun minutesUntilQuietEnd(now: Int, start: Int, end: Int): Int {
        if (!isQuietTime(now, start, end)) return 0
        return if (now < end) end - now else (24 * 60 - now) + end
    }

    /**
     * Posts the pending notification if conditions allow right now
     * (permission granted, outside quiet hours, app closed when that
     * setting is on). Otherwise keeps it pending; quiet-hours deferral
     * schedules a one-time worker for the end of the quiet window, and
     * only-when-closed is flushed from MainActivity.onPause.
     */
    fun tryFlush(ctx: Context) = synchronized(lock) {
        tryFlush(ctx, prefs(ctx))
    }

    private fun tryFlush(ctx: Context, p: SharedPreferences) {
        val pending = loadPending(p)
        if (pending.isEmpty()) return
        if (!p.getBoolean("enabled", true) ||
            !p.getBoolean("newVideos", true)
        ) {
            savePending(p, emptyList())
            return
        }
        if (!hasNotifPermission(ctx)) return // flushes after user grants
        if (p.getBoolean("quietEnabled", false)) {
            val start = p.getInt("quietStartMinutes", 23 * 60)
            val end = p.getInt("quietEndMinutes", 7 * 60)
            val now = nowMinutes()
            if (isQuietTime(now, start, end)) {
                scheduleQuietFlush(ctx, minutesUntilQuietEnd(now, start, end) + 1)
                return
            }
        }
        if (p.getBoolean("onlyWhenClosed", true) && appInForeground) return
        postNewVideosNotification(ctx, pending)
        savePending(p, emptyList())
    }

    // ----------------------------------------------------------- notification

    fun ensureChannel(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val ar = ar(ctx)
        val channel = NotificationChannel(
            CHANNEL_ID,
            if (ar) "فيديوهات جديدة" else "New videos",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = if (ar)
                "تنبيه عند إضافة فيديوهات جديدة إلى الجهاز"
            else
                "Alerts when new videos are added to your device"
        }
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm?.createNotificationChannel(channel)
    }

    private fun displayName(name: String): String =
        name.substringBeforeLast('.', name).ifEmpty { name }

    private fun fmtDuration(ms: Long): String {
        if (ms <= 0) return ""
        val totalSec = ms / 1000
        val h = totalSec / 3600
        val m = (totalSec % 3600) / 60
        val s = totalSec % 60
        return if (h > 0) "%d:%02d:%02d".format(h, m, s)
        else "%d:%02d".format(m, s)
    }

    private fun thumbnail(ctx: Context, id: Long): Bitmap? {
        if (Build.VERSION.SDK_INT < 29) return null
        return try {
            val uri = ContentUris.withAppendedId(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id,
            )
            ctx.contentResolver.loadThumbnail(uri, Size(512, 288), null)
        } catch (_: Exception) {
            null
        }
    }

    private fun openIntent(ctx: Context, action: String, videoId: Long): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_ACTION, action)
            if (videoId >= 0) putExtra(EXTRA_VIDEO_ID, videoId)
        }
        return PendingIntent.getActivity(
            ctx,
            if (videoId >= 0) (10000 + (videoId % 100000)).toInt() else 9999,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun baseBuilder(ctx: Context): NotificationCompat.Builder {
        ensureChannel(ctx)
        return NotificationCompat.Builder(ctx, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_nova)
            .setColor(0xFF7C4DFF.toInt())
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_SOCIAL)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setGroup("nova_new_videos_group")
    }

    private fun postNewVideosNotification(ctx: Context, rows: List<VideoRow>) {
        if (rows.isEmpty() || !hasNotifPermission(ctx)) return
        val ar = ar(ctx)
        val names = rows.map { displayName(it.name) }
        val builder = baseBuilder(ctx)
        when {
            rows.size == 1 -> {
                val row = rows.first()
                val subtitle = listOf(row.folder, fmtDuration(row.durationMs))
                    .filter { it.isNotEmpty() }.joinToString(" • ")
                builder
                    .setContentTitle(if (ar) "فيديو جديد" else "New video")
                    .setContentText(names.first())
                    .setStyle(
                        NotificationCompat.BigTextStyle()
                            .bigText(
                                if (subtitle.isEmpty()) names.first()
                                else "${names.first()}\n$subtitle",
                            ),
                    )
                    .setContentIntent(openIntent(ctx, ACTION_VIDEO, row.id))
                    .addAction(
                        R.drawable.ic_stat_nova,
                        if (ar) "تشغيل" else "Play",
                        openIntent(ctx, ACTION_VIDEO, row.id),
                    )
                thumbnail(ctx, row.id)?.let { bmp ->
                    builder.setLargeIcon(bmp)
                    builder.setStyle(
                        NotificationCompat.BigPictureStyle()
                            .bigPicture(bmp)
                            .bigLargeIcon(null as Bitmap?)
                            .setSummaryText(
                                if (subtitle.isEmpty()) names.first()
                                else "${names.first()}\n$subtitle",
                            ),
                    )
                }
            }
            rows.size == 2 -> {
                builder
                    .setContentTitle(if (ar) "فيديوهان جديدان" else "2 new videos")
                    .setContentText("${names[0]}، ${names[1]}")
                    .setStyle(
                        NotificationCompat.BigTextStyle()
                            .bigText("${names[0]}\n${names[1]}"),
                    )
                    .setContentIntent(openIntent(ctx, ACTION_RECENT, -1))
            }
            else -> {
                val shown = names.take(5)
                val extra = rows.size - shown.size
                val lines = shown + if (extra > 0)
                    listOf(if (ar) "+$extra أخرى" else "+$extra more")
                else emptyList()
                val style = NotificationCompat.InboxStyle()
                lines.forEach { style.addLine(it) }
                builder
                    .setContentTitle(
                        if (ar) "تمت إضافة ${rows.size} فيديوهات جديدة"
                        else "${rows.size} new videos added",
                    )
                    .setContentText(lines.joinToString("، "))
                    .setStyle(style)
                    .setContentIntent(openIntent(ctx, ACTION_RECENT, -1))
            }
        }
        try {
            NotificationManagerCompat.from(ctx).notify(NOTIF_ID, builder.build())
        } catch (_: SecurityException) {
            // Permission revoked between check and post; stay silent.
        }
    }

    /** Test notification from settings. Returns false if permission missing. */
    fun postTestNotification(ctx: Context): Boolean {
        if (!hasNotifPermission(ctx)) return false
        val ar = ar(ctx)
        val notification = baseBuilder(ctx)
            .setContentTitle(if (ar) "إشعار تجريبي" else "Test notification")
            .setContentText(
                if (ar)
                    "إشعارات NOVA PLAYER تعمل. ستُشعَر عند إضافة فيديوهات جديدة."
                else
                    "NOVA PLAYER notifications work. You will be alerted when new videos are added.",
            )
            .setContentIntent(openIntent(ctx, ACTION_RECENT, -1))
            .build()
        return try {
            NotificationManagerCompat.from(ctx).notify(TEST_NOTIF_ID, notification)
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
