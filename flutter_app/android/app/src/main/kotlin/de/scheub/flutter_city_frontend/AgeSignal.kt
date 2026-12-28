package de.scheub.flutter_city_frontend

import android.app.Activity
import android.content.Context
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature

/**
 * Asks the store for the age group (lib/services/age_signal), and only where the store says a law makes sharing it
 * mandatory: nobody else is asked, and no window of the store appears. The answer is not read, and a failure is not
 * reported: nothing in the game depends on either.
 */
object AgeSignal {
    fun ask(activity: Activity) = quietly {
        val context: Context = activity.applicationContext
        val manager = AgeSignalsManagerFactory.create(context)
        manager.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build())
            .addOnSuccessListener { applicable ->
                if (ApplicableAgeFeature.MANDATORY_SHARING !in applicable.features()) return@addOnSuccessListener
                quietly {
                    val access = AgeSignalsAccessRequest.builder().setActivity(activity).build()
                    manager.requestAgeSignalsAccess(access).addOnSuccessListener {
                        if (it.ageSignalsStatus() == AgeSignalsStatus.SHARED) {
                            quietly { manager.checkAgeSignals(AgeSignalsRequest.builder().build()) }
                        }
                    }
                }
            }
    }

    private fun quietly(block: () -> Unit) {
        try {
            block()
        } catch (_: Exception) {
        }
    }
}
