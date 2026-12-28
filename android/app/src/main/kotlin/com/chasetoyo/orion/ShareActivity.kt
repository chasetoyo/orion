package com.chasetoyo.orion

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * What other apps share files to. Passes the file to [MainActivity] and closes.
 *
 * A separate activity because Android starts the target of a share inside the
 * sharing app's task. As that target, [MainActivity] would be a second copy of
 * Orion, with a second connection to the same database.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val main = checkNotNull(packageManager.getLaunchIntentForPackage(packageName))
        main.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        try {
            startActivity(
                Intent(main).apply {
                    sharedUri()?.let {
                        clipData = ClipData.newRawUri(null, it)
                        putExtra(SharedDocuments.EXTRA_SHARED, true)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                },
            )
        } catch (_: SecurityException) {
            // The sender never gave Orion access to the file.
            startActivity(main)
        }
        finish()
    }

    @Suppress("DEPRECATION") // The typed getter needs API 33.
    private fun sharedUri(): Uri? =
        if (intent.action == Intent.ACTION_SEND) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        } else {
            intent.data
        }
}
