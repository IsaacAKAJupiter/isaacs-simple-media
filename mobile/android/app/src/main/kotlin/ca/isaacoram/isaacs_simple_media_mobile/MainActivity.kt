package ca.isaacoram.isaacs_simple_media_mobile

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var sharedFiles: SharedFiles? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sharedFiles?.close()
        sharedFiles = SharedFiles(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A restored activity gets the intent that it has already handled.
        if (savedInstanceState == null) sharedFiles?.receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedFiles?.receive(intent)
    }

    override fun onDestroy() {
        sharedFiles?.close()
        sharedFiles = null
        super.onDestroy()
    }
}
