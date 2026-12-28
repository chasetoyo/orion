package com.chasetoyo.orion

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        deleteBiometricSignIn()
    }

    /**
     * Earlier builds could save the account's password, encrypted, behind a
     * fingerprint. The feature is gone, so the password and the key wrapped
     * beside it go too. Nothing to delete is the normal case.
     */
    private fun deleteBiometricSignIn() {
        val namespace = "orion_biometric_sign_in"
        listOf(
            namespace,
            "FlutterSecureKeyStorage:$namespace",
            "FlutterSecureStorageConfiguration:$namespace",
        ).forEach { deleteSharedPreferences(it) }
    }
}
