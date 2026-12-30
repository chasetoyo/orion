package com.chasetoyo.orion

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private val sharedDocuments by lazy { SharedDocuments(applicationContext) }
    private val pictureShare by lazy { PictureShare(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        deleteBiometricSignIn()
        // A restored activity still has the intent it first started with.
        if (savedInstanceState == null) sharedDocuments.receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedDocuments.receive(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sharedDocuments.attach(flutterEngine.dartExecutor.binaryMessenger)
        pictureShare.attach(flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sharedDocuments.detach()
        pictureShare.detach()
        super.cleanUpFlutterEngine(flutterEngine)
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
