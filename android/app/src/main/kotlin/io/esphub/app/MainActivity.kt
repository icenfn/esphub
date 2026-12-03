package io.esphub.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var usb: UsbSerialPlugin? = null
    private var files: FilePickPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        usb = UsbSerialPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        files = FilePickPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onDestroy() {
        usb?.release()
        super.onDestroy()
    }
}
