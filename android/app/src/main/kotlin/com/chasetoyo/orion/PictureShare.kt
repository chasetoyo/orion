package com.chasetoyo.orion

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.provider.Telephony
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Sends a picture straight to one app, for `ChannelPictureSharer` in Dart.
 *
 * The same request the phone's own share menu makes, addressed to one app, so
 * none of them needs an account or a key. An app that takes pictures in more
 * than one place, as Instagram does, asks which.
 */
class PictureShare(private val activity: Activity) {
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "orion/picture_share").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(APPS.filter { canOpen(it) })
                    "share" -> share(
                        app = call.argument<String>("app")!!,
                        path = call.argument<String>("path")!!,
                        result = result,
                    )
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun canOpen(app: String): Boolean {
        val target = packageOf(app) ?: return false
        val intent = sendIntent().setPackage(target)
        return intent.resolveActivity(activity.packageManager) != null
    }

    private fun share(app: String, path: String, result: MethodChannel.Result) {
        val target = packageOf(app) ?: return result.error("unavailable", app, null)
        try {
            val picture = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.pictures",
                File(path),
            )
            activity.startActivity(
                sendIntent().apply {
                    setPackage(target)
                    putExtra(Intent.EXTRA_STREAM, picture)
                    // The read permission only reaches the app through this.
                    clipData = ClipData.newRawUri(null, picture)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                },
            )
            result.success(null)
        } catch (error: ActivityNotFoundException) {
            result.error("unavailable", error.toString(), null)
        } catch (error: IllegalArgumentException) {
            result.error("unreadable", error.toString(), null)
        }
    }

    private fun sendIntent() = Intent(Intent.ACTION_SEND).setType("image/png")

    /** Messages is whichever app the driver has set to handle texts. */
    private fun packageOf(app: String): String? = when (app) {
        "messages" -> Telephony.Sms.getDefaultSmsPackage(activity)
        "instagram" -> "com.instagram.android"
        "whatsapp" -> "com.whatsapp"
        "snapchat" -> "com.snapchat.android"
        "facebook" -> "com.facebook.katana"
        "x" -> "com.twitter.android"
        else -> null
    }

    private companion object {
        /** `ShareApp` in Dart. */
        val APPS = listOf("messages", "instagram", "whatsapp", "snapchat", "facebook", "x")
    }
}

/** Its own class, so it can't clash with a plugin's provider when merged. */
class PictureProvider : FileProvider()
