package com.chasetoyo.orion

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

/**
 * Holds the file another app shared to Orion until `ChannelSharedDocuments` in
 * Dart takes it.
 */
class SharedDocuments(private val context: Context) {
    private var waiting: Uri? = null
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "orion/shared_documents").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    take((call.arguments as Number).toInt(), result)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    /** Takes the file [ShareActivity] passed on, if [intent] carries one. */
    fun receive(intent: Intent?) {
        // Reopening Orion from the recents list replays the intent it was
        // started with, long after that file was dealt with.
        if (intent == null ||
            !intent.getBooleanExtra(EXTRA_SHARED, false) ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return
        }
        val uri = intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri ?: return
        if (!isForeign(uri)) return
        waiting = uri
        channel?.invokeMethod("arrived", null)
    }

    /**
     * Whether [uri] is another app's to share. Any app can send Orion a link,
     * and one naming Orion's own files would have it upload private data.
     */
    private fun isForeign(uri: Uri): Boolean {
        val authority = uri.authority?.substringAfterLast('@') ?: return false
        return uri.scheme == ContentResolver.SCHEME_CONTENT &&
            !authority.startsWith(context.packageName)
    }

    private fun take(maxBytes: Int, result: MethodChannel.Result) {
        val uri = waiting ?: return result.success(null)
        waiting = null
        val main = Handler(Looper.getMainLooper())
        // The file may still be downloading from the other app's cloud.
        thread {
            try {
                val bytes = read(uri, maxBytes)
                val name = nameOf(uri)
                main.post {
                    if (bytes == null) {
                        result.error("too_large", null, null)
                    } else {
                        result.success(mapOf("name" to name, "bytes" to bytes))
                    }
                }
            } catch (error: Exception) {
                main.post { result.error("unopenable", error.toString(), null) }
            }
        }
    }

    /** Null once the file runs past [maxBytes]; its stated size can be wrong. */
    private fun read(uri: Uri, maxBytes: Int): ByteArray? {
        val stream = checkNotNull(context.contentResolver.openInputStream(uri))
        return stream.use { input ->
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (out.size() + count > maxBytes) return null
                out.write(buffer, 0, count)
            }
            out.toByteArray()
        }
    }

    private fun nameOf(uri: Uri): String {
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME)
        val name = context.contentResolver.query(uri, columns, null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
        return name ?: uri.lastPathSegment ?: "recording"
    }

    companion object {
        const val EXTRA_SHARED = "com.chasetoyo.orion.SHARED"
    }
}
