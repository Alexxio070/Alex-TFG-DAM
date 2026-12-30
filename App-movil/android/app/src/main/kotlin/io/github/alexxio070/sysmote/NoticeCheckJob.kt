package io.github.alexxio070.sysmote

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context

private const val JOB_ID = 1

// El mínimo que admite Android para una tarea periódica.
private const val PERIOD_MS = 15 * 60 * 1000L

/** Arranca otra vez [NoticeService] si el sistema o el fabricante lo han cerrado. */
class NoticeCheckJob : JobService() {
    companion object {
        fun schedule(context: Context) {
            val scheduler = context.getSystemService(JobScheduler::class.java)
            if (scheduler.getPendingJob(JOB_ID) != null) return
            val job = ComponentName(context, NoticeCheckJob::class.java)
            scheduler.schedule(JobInfo.Builder(JOB_ID, job).setPeriodic(PERIOD_MS).build())
        }

        fun cancel(context: Context) =
            context.getSystemService(JobScheduler::class.java).cancel(JOB_ID)
    }

    override fun onStartJob(params: JobParameters): Boolean {
        if (!NoticeService.running) NoticeService.start(this)
        return false
    }

    override fun onStopJob(params: JobParameters) = false
}
