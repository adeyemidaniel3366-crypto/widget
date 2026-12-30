package com.example.widget

import android.content.Context
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.fitness.FitnessLocal
import com.google.android.gms.fitness.LocalRecordingClient
import com.google.android.gms.fitness.data.LocalDataType
import com.google.android.gms.fitness.data.LocalField
import com.google.android.gms.fitness.request.LocalDataReadRequest
import java.util.Calendar
import java.util.concurrent.TimeUnit

/**
 * Today's steps from the phone's own step sensor.
 *
 * The raw TYPE_STEP_COUNTER sensor reports steps since the last reboot
 * and is not delivered to background apps, so it cannot answer "how
 * many today". The on-device Recording API (Play services, no account)
 * keeps counting while the app is closed and can be read per day.
 */
internal object StepRecorder {
    fun isAvailable(context: Context): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(
            context,
            LocalRecordingClient.LOCAL_RECORDING_CLIENT_MIN_VERSION_CODE,
        ) == ConnectionResult.SUCCESS

    /**
     * Calls [done] with steps since local midnight, or null when the
     * phone cannot provide them. Subscribing is idempotent, so every
     * read makes sure counting is on.
     */
    fun readToday(context: Context, done: (Int?) -> Unit) {
        if (!isAvailable(context)) {
            done(null)
            return
        }
        try {
            val client = FitnessLocal.getLocalRecordingClient(context)
            client.subscribe(LocalDataType.TYPE_STEP_COUNT_DELTA)
                .addOnFailureListener { done(null) }
                .addOnSuccessListener {
                    val midnight = Calendar.getInstance().apply {
                        set(Calendar.HOUR_OF_DAY, 0)
                        set(Calendar.MINUTE, 0)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }.timeInMillis
                    val now = maxOf(System.currentTimeMillis(), midnight + 1000)
                    val request = LocalDataReadRequest.Builder()
                        .aggregate(LocalDataType.TYPE_STEP_COUNT_DELTA)
                        .bucketByTime(1, TimeUnit.DAYS)
                        .setTimeRange(midnight, now, TimeUnit.MILLISECONDS)
                        .build()
                    client.readData(request)
                        .addOnFailureListener { done(null) }
                        .addOnSuccessListener { response ->
                            var steps = 0
                            for (bucket in response.buckets) {
                                for (set in bucket.dataSets) {
                                    for (point in set.dataPoints) {
                                        steps += point.getValue(LocalField.FIELD_STEPS).asInt()
                                    }
                                }
                            }
                            done(steps)
                        }
                }
        } catch (_: Exception) {
            done(null)
        }
    }
}
