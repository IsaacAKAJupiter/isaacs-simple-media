package ca.isaacoram.isaacs_simple_media_mobile

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var sharedFiles: SharedFiles? = null

    /** An intent that came before the Flutter engine, which starts after [onCreate]. */
    private var waitingIntent: Intent? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sharedFiles?.close()
        sharedFiles = SharedFiles(this, flutterEngine.dartExecutor.binaryMessenger)
        waitingIntent?.let(::receive)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // A restored activity gets the intent that it has already handled.
        if (savedInstanceState == null) waitingIntent = intent
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
    }

    private fun receive(intent: Intent) {
        val sharedFiles = sharedFiles
        waitingIntent = if (sharedFiles == null) intent else null
        sharedFiles?.receive(intent)
    }

    override fun onDestroy() {
        sharedFiles?.close()
        sharedFiles = null
        super.onDestroy()
    }
}
