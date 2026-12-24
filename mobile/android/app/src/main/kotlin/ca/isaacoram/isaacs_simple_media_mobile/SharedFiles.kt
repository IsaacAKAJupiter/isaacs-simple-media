package ca.isaacoram.isaacs_simple_media_mobile

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Takes photos and videos that another app shares to this one. They are only
 * copied once the Dart side asks, which it does after the app was unlocked.
 */
class SharedFiles(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "isaacs_simple_media/shared_files")
    private val executor = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())
    private val waiting = mutableListOf<Uri>()

    /** Flutter keeps messages from before that, so files would be announced twice. */
    private var dartHasAsked = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "count" -> {
                    dartHasAsked = true
                    result.success(waiting.size)
                }
                "take" -> {
                    val uris = waiting.toList()
                    waiting.clear()
                    executor.execute {
                        deleteOldCopies()
                        val files = uris.map(::copy)
                        mainThread.post { result.success(files) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun receive(intent: Intent) {
        // Opening the app from the recent apps delivers the same share again.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return

        val uris = sharedUris(intent).filter(::isAllowed)
        if (uris.isEmpty()) return
        waiting.addAll(uris)
        if (dartHasAsked) channel.invokeMethod("shared", null)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }

    @Suppress("DEPRECATION")
    private fun sharedUris(intent: Intent): List<Uri> = when (intent.action) {
        Intent.ACTION_SEND ->
            listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
        Intent.ACTION_SEND_MULTIPLE ->
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty().filterNotNull()
        else -> emptyList()
    }

    /** Keeps other apps from making this one upload its own private files. */
    private fun isAllowed(uri: Uri) =
        uri.scheme == ContentResolver.SCHEME_CONTENT &&
            uri.authority?.startsWith(context.packageName) == false

    /** Returns the name, and the path of the copy unless it failed. */
    private fun copy(uri: Uri): Map<String, String?> {
        var name = "file"
        val folder = File(sharedFolder(), UUID.randomUUID().toString())
        return try {
            name = fileName(uri)
            folder.mkdirs()
            val file = File(folder, name)
            context.contentResolver.openInputStream(uri)!!.use { input ->
                file.outputStream().use { input.copyTo(it) }
            }
            mapOf("name" to name, "path" to file.path)
        } catch (e: Exception) {
            Log.w("SharedFiles", "Unable to read a shared file", e)
            folder.deleteRecursively()
            mapOf("name" to name, "path" to null)
        }
    }

    private fun fileName(uri: Uri): String {
        val resolver = context.contentResolver
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME)
        val given = resolver.query(uri, columns, null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
        // The name comes from another app, so it must not lead to another folder.
        val name = (given ?: "shared")
            .replace(Regex("[\\\\/:*?\"<>|\\p{Cntrl}]"), "_")
            .trim('.', ' ')
            .takeLast(120)
            .ifEmpty { "shared" }
        if (name.contains('.')) return name

        val extension =
            MimeTypeMap.getSingleton().getExtensionFromMimeType(resolver.getType(uri))
        return if (extension == null) name else "$name.$extension"
    }

    private fun sharedFolder() = File(context.cacheDir, "shared_files")

    /** Removes copies that were left behind, but not ones still being uploaded. */
    private fun deleteOldCopies() {
        val yesterday = System.currentTimeMillis() - 24 * 60 * 60 * 1000
        sharedFolder().listFiles()
            ?.filter { it.lastModified() < yesterday }
            ?.forEach { it.deleteRecursively() }
    }
}
