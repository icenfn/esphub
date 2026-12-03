package io.esphub.app

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import com.hoho.android.usbserial.driver.UsbSerialDriver
import com.hoho.android.usbserial.driver.UsbSerialPort
import com.hoho.android.usbserial.driver.UsbSerialProber
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * USB 串口平台通道：io.esphub.app/usb + io.esphub.app/usb_rx。
 * 驱动来自 usb-serial-for-android（CP210x / CH34x / FTDI / PL2303 / CDC）。
 */
class UsbSerialPlugin(
    private val activity: MainActivity,
    messenger: io.flutter.plugin.common.BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val ACTION_PERMISSION = "io.esphub.app.action.USB_PERMISSION"
    }

    private val method = MethodChannel(messenger, "io.esphub.app/usb")
    private val events = EventChannel(messenger, "io.esphub.app/usb_rx")
    private val manager: UsbManager = activity.getSystemService(Context.USB_SERVICE) as UsbManager
    private val pool = Executors.newSingleThreadExecutor()

    private var port: UsbSerialPort? = null
    private var sink: EventChannel.EventSink? = null
    private var reading = false

    private val permReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action != ACTION_PERMISSION) return
            val dev = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE) ?: return
            if (intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)) {
                openDevice(dev.deviceName)
            }
        }
    }

    init {
        method.setMethodCallHandler(this)
        events.setStreamHandler(this)
        val f = IntentFilter(ACTION_PERMISSION)
        try {
            activity.registerReceiver(permReceiver, f, Context.RECEIVER_NOT_EXPORTED)
        } catch (e: Exception) {
            activity.registerReceiver(permReceiver, f)
        }
    }

    private fun drivers(): List<UsbSerialDriver> =
        UsbSerialProber.getDefaultProber().findAllDrivers(manager)

    private fun findDriver(name: String): UsbSerialDriver? =
        drivers().firstOrNull { it.device.deviceName == name }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "listDevices" -> result.also1 {
                val list = drivers().map { d ->
                    mapOf(
                        "deviceName" to d.device.deviceName,
                        "vendorId" to d.device.vendorId,
                        "productId" to d.device.productId,
                        "driverName" to d.javaClass.simpleName,
                        "hasPermission" to manager.hasPermission(d.device),
                    )
                }
                result.success(list)
            }
            "hasPermission" -> {
                val d = findDriver(call.arg<String>("deviceName"))
                result.success(d != null && manager.hasPermission(d.device))
            }
            "requestPermission" -> {
                val d = findDriver(call.arg<String>("deviceName"))
                if (d == null) {
                    result.success(false)
                } else if (manager.hasPermission(d.device)) {
                    result.success(true)
                } else {
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                        (if (android.os.Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
                    manager.requestPermission(
                        d.device,
                        PendingIntent.getBroadcast(activity, 0, Intent(ACTION_PERMISSION), flags),
                    )
                    result.success(true)
                }
            }
            "open" -> openDevice(call.arg("deviceName"), result)
            "setParameters" -> {
                val p = port
                if (p == null) result.error("no_port", "not open", null)
                else {
                    p.setParameters(
                        call.arg<Int>("baud"),
                        call.arg<Int>("dataBits"),
                        call.arg<Int>("stopBits"),
                        call.arg<Int>("parity"),
                    )
                    result.success(null)
                }
            }
            "setModem" -> {
                val p = port
                if (p == null) result.error("no_port", "not open", null)
                else {
                    call.arg<Boolean?>("dtr")?.let { p.setDTR(it) }
                    call.arg<Boolean?>("rts")?.let { p.setRTS(it) }
                    result.success(null)
                }
            }
            "write" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val p = port
                if (bytes == null || p == null) result.error("bad", "no data or port", null)
                else pool.execute {
                    try {
                        var off = 0
                        while (off < bytes.size) {
                            off += p.write(bytes, off, bytes.size - off, 5000)
                        }
                    } catch (e: Exception) {
                        sink?.error("write", e.message, null)
                    }
                }
                result.success(null)
            }
            "isOpen" -> result.success(port != null)
            "close" -> {
                closePort()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private inline fun <reified T> MethodCall.arg(name: String): T? = argument(name)

    private fun MethodChannel.Result.also1(block: () -> Unit) = block()

    private fun openDevice(name: String, result: MethodChannel.Result? = null) {
        val d = findDriver(name)
        if (d == null) {
            result?.error("no_device", "device not found", null)
            return
        }
        if (!manager.hasPermission(d.device)) {
            result?.error("no_permission", "permission not granted", null)
            return
        }
        closePort()
        try {
            val connection = manager.openConnection(d.device)
            val p = d.ports.first()
            p.open(connection)
            port = p
            startReading()
            result?.success(true)
        } catch (e: Exception) {
            result?.error("open", e.message, null)
        }
    }

    private fun startReading() {
        val p = port ?: return
        reading = true
        pool.execute {
            val buf = ByteArray(4096)
            while (reading) {
                try {
                    val n = p.read(buf, 200)
                    if (n > 0) {
                        val copy = buf.copyOf(n)
                        activity.runOnUiThread { sink?.success(copy) }
                    }
                } catch (e: Exception) {
                    if (reading) activity.runOnUiThread { sink?.error("read", e.message, null) }
                    reading = false
                }
            }
        }
    }

    private fun closePort() {
        reading = false
        try {
            port?.close()
        } catch (_: Exception) {
        }
        port = null
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
        this.sink = sink
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    fun release() {
        closePort()
        pool.shutdownNow()
        try {
            activity.unregisterReceiver(permReceiver)
        } catch (_: Exception) {
        }
        events.setStreamHandler(null)
    }
}
