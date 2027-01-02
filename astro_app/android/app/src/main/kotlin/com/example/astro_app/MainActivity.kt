package com.example.astro_app

import android.content.Intent
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astro_app/phone").setMethodCallHandler { call, result ->
            if (call.method == "pick") pickPhone(result) else result.notImplemented()
        }
    }

    /** Shows Google's list of this phone's own numbers. Answers null if there is none or the user closes it. */
    private fun pickPhone(result: MethodChannel.Result) {
        if (pending != null) return result.success(null)
        pending = result
        Identity.getSignInClient(this)
            .getPhoneNumberHintIntent(GetPhoneNumberHintIntentRequest.builder().build())
            .addOnSuccessListener { hint ->
                try {
                    startIntentSenderForResult(hint.intentSender, PICK_PHONE, null, 0, 0, 0)
                } catch (e: Exception) {
                    answer(null)
                }
            }
            .addOnFailureListener { answer(null) }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_PHONE) {
            @Suppress("DEPRECATION")
            return super.onActivityResult(requestCode, resultCode, data)
        }
        answer(
            try {
                Identity.getSignInClient(this).getPhoneNumberFromIntent(data)
            } catch (e: Exception) {
                null
            },
        )
    }

    private fun answer(phone: String?) {
        pending?.success(phone)
        pending = null
    }

    private companion object {
        const val PICK_PHONE = 7301
    }
}
