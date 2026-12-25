package com.novaplayer.app

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Background new-video check. Runs periodically (user-selected frequency,
 * WorkManager minimum 15 minutes) and once at the end of quiet hours to
 * flush deferred notifications. All logic lives in [NovaNotifications].
 */
class NewVideoWorker(
    context: Context,
    params: WorkerParameters,
) : Worker(context, params) {
    override fun doWork(): Result {
        return try {
            NovaNotifications.check(applicationContext)
            Result.success()
        } catch (_: Exception) {
            // Never retry-storm for a notification check; the next periodic
            // run (or app-open check) will catch up via the known-ID diff.
            Result.success()
        }
    }
}
