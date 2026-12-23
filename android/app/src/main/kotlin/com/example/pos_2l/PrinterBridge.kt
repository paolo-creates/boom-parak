package com.example.pos_2l

import android.Manifest
import android.app.PendingIntent
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.usb.*
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import com.hoho.android.usbserial.driver.UsbSerialPort
import com.hoho.android.usbserial.driver.UsbSerialProber
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** All socket, serial and USB writes run on one worker. No connection is opened twice. */
class PrinterBridge(private val activity: MainActivity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val channel = MethodChannel(messenger, "boom_parak/printer")
    private val events = EventChannel(messenger, "boom_parak/printer_events")
    private val worker = Executors.newSingleThreadExecutor()
    private val watchdog = Executors.newSingleThreadScheduledExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val usb = activity.getSystemService(Context.USB_SERVICE) as UsbManager
    private val bt: BluetoothAdapter? get() = BluetoothAdapter.getDefaultAdapter()
    private var sink: EventChannel.EventSink? = null
    private var socket: BluetoothSocket? = null
    private var output: OutputStream? = null
    private var serial: UsbSerialPort? = null
    private var usbConnection: UsbDeviceConnection? = null
    private var endpoint: UsbEndpoint? = null
    private var connectedId: String? = null
    private var connectedMode: String? = null
    private var connectedUsbId: Int? = null
    private var permissionResult: MethodChannel.Result? = null
    private var usbResult: MethodChannel.Result? = null
    private var scanResult: MethodChannel.Result? = null
    private val found = linkedMapOf<String, Map<String, Any?>>()
    private val usbPermissionAction = activity.packageName + ".PRINTER_USB_PERMISSION"
    private var closed = false

    private val receiver = object : BroadcastReceiver() {
        @Suppress("DEPRECATION")
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                BluetoothDevice.ACTION_FOUND -> {
                    val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    if (device != null && scanResult != null) found[device.address] = btMap(device)
                }
                BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> finishScan()
                BluetoothDevice.ACTION_ACL_DISCONNECTED -> {
                    val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    worker.execute {
                        if (connectedMode == "bluetooth" && device?.address == connectedId) {
                            clearConnection()
                            emit("disconnected", "Bluetooth printer disconnected.")
                        }
                    }
                }
                BluetoothAdapter.ACTION_STATE_CHANGED -> {
                    if (intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, -1) == BluetoothAdapter.STATE_OFF) {
                        worker.execute {
                            if (connectedMode == "bluetooth") {
                                clearConnection()
                                emit("disconnected", "Bluetooth was turned off.")
                            }
                        }
                    }
                }
                usbPermissionAction -> {
                    val result = usbResult
                    usbResult = null
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    result?.success(device != null && usb.hasPermission(device))
                }
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    worker.execute {
                        if (device != null && device.deviceId == connectedUsbId) {
                            clearConnection()
                            emit("disconnected", "USB cable disconnected.")
                        }
                        emit("devicesChanged")
                    }
                }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> emit("devicesChanged")
            }
        }
    }

    init {
        channel.setMethodCallHandler(this)
        events.setStreamHandler(this)
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
            addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED)
            addAction(BluetoothAdapter.ACTION_STATE_CHANGED)
            addAction(usbPermissionAction)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= 33)
            activity.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        else activity.registerReceiver(receiver, filter)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }

    private fun emit(state: String, message: String? = null) {
        main.post { if (!closed) sink?.success(mapOf("state" to state, "message" to message)) }
    }

    private fun neededPermissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= 31) arrayOf(Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_CONNECT)
        else arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)

    private fun btAllowed() = neededPermissions().all {
        ContextCompat.checkSelfPermission(activity, it) == PackageManager.PERMISSION_GRANTED
    }

    fun onPermissionsResult(code: Int) {
        if (code == 7124) {
            permissionResult?.success(btAllowed())
            permissionResult = null
        }
    }

    @Suppress("MissingPermission")
    private fun btMap(device: BluetoothDevice): Map<String, Any?> = mapOf(
        "id" to device.address, "name" to (device.name ?: "Unknown Bluetooth device"),
        "paired" to (device.bondState == BluetoothDevice.BOND_BONDED))

    private fun finishScan() {
        scanResult?.success(found.values.toList())
        scanResult = null
    }

    private fun background(result: MethodChannel.Result, action: () -> Any?) {
        worker.execute {
            try {
                val value = action()
                main.post { result.success(value) }
            } catch (e: Exception) {
                clearConnection()
                emit("error", e.message ?: "Printer communication failed.")
                main.post { result.error("PRINTER_ERROR", e.message ?: "Printer communication failed.", null) }
            }
        }
    }

    @Suppress("MissingPermission")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "permissions" -> {
                    if (btAllowed()) result.success(true)
                    else if (permissionResult != null) result.error("BUSY", "Permission request pending.", null)
                    else {
                        permissionResult = result
                        activity.requestPermissions(neededPermissions(), 7124)
                    }
                }
                "paired" -> {
                    require(btAllowed()) { "Bluetooth permission required." }
                    result.success(bt?.bondedDevices?.map { btMap(it) } ?: emptyList<Any>())
                }
                "scan" -> {
                    require(btAllowed()) { "Bluetooth permission required." }
                    val adapter = bt ?: error("Bluetooth is unavailable.")
                    require(adapter.isEnabled) { "Turn on Bluetooth first." }
                    require(scanResult == null) { "A scan is already running." }
                    found.clear()
                    if (adapter.isDiscovering) adapter.cancelDiscovery()
                    scanResult = result
                    if (!adapter.startDiscovery()) {
                        scanResult = null
                        error("Could not start Bluetooth discovery.")
                    }
                    main.postDelayed({
                        if (scanResult === result) {
                            adapter.cancelDiscovery()
                            finishScan()
                        }
                    }, 15000)
                }
                "pair" -> {
                    require(btAllowed()) { "Bluetooth permission required." }
                    val device = bt?.getRemoteDevice(call.argument<String>("id")!!)
                        ?: error("Bluetooth unavailable.")
                    bt?.cancelDiscovery()
                    result.success(device.bondState == BluetoothDevice.BOND_BONDED || device.createBond())
                }
                "usbDevices" -> result.success(usb.deviceList.values.map { d ->
                    mapOf("id" to d.deviceName, "name" to (d.productName ?: d.deviceName),
                        "vid" to d.vendorId, "pid" to d.productId, "permission" to usb.hasPermission(d))
                })
                "usbPermission" -> {
                    val device = usb.deviceList[call.argument<String>("id")]
                        ?: error("USB device is no longer attached.")
                    if (usb.hasPermission(device)) result.success(true)
                    else {
                        require(usbResult == null) { "USB permission request pending." }
                        usbResult = result
                        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                            (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                        val intent = PendingIntent.getBroadcast(activity, 0,
                            Intent(usbPermissionAction).setPackage(activity.packageName), flags)
                        usb.requestPermission(device, intent)
                    }
                }
                "connect" -> {
                    val args = call.arguments as Map<*, *>
                    background(result) {
                        val mode = args["mode"] as String
                        val id = args["id"] as String
                        if (connectedId == id && connectedMode == mode) return@background true
                        clearConnection()
                        emit("connecting")
                        if (mode == "bluetooth") {
                            require(btAllowed()) { "Bluetooth permission required." }
                            val adapter = bt ?: error("Bluetooth unavailable.")
                            require(adapter.isEnabled) { "Turn on Bluetooth first." }
                            adapter.cancelDiscovery()
                            val device = adapter.getRemoteDevice(id)
                            require(device.bondState == BluetoothDevice.BOND_BONDED) { "Pair the printer first." }
                            val s = device.createRfcommSocketToServiceRecord(
                                UUID.fromString("00001101-0000-1000-8000-00805F9B34FB"))
                            socket = s
                            val timeout = watchdog.schedule({ try { s.close() } catch (_: Exception) {} },
                                15, TimeUnit.SECONDS)
                            try { s.connect() } finally { timeout.cancel(false) }
                            output = s.outputStream
                        } else {
                            val exact = usb.deviceList[id]
                            val matches = usb.deviceList.values.filter {
                                it.vendorId == (args["vid"] as? Number)?.toInt() &&
                                    it.productId == (args["pid"] as? Number)?.toInt()
                            }
                            val d = exact ?: matches.singleOrNull() ?: error("USB printer not attached.")
                            require(usb.hasPermission(d)) { "Grant USB permission in printer settings." }
                            val connection = usb.openDevice(d) ?: error("Cannot open USB device.")
                            usbConnection = connection
                            connectedUsbId = d.deviceId
                            val driver = UsbSerialProber.getDefaultProber().probeDevice(d)
                            if (driver != null && driver.ports.isNotEmpty()) {
                                val port = driver.ports[0]
                                serial = port
                                port.open(connection)
                                port.setParameters((args["baud"] as? Number)?.toInt() ?: 9600,
                                    8, UsbSerialPort.STOPBITS_1, UsbSerialPort.PARITY_NONE)
                            } else {
                                var claimed: UsbInterface? = null
                                var out: UsbEndpoint? = null
                                for (i in 0 until d.interfaceCount) {
                                    val iface = d.getInterface(i)
                                    if (iface.interfaceClass != UsbConstants.USB_CLASS_PRINTER) continue
                                    for (j in 0 until iface.endpointCount) {
                                        val ep = iface.getEndpoint(j)
                                        if (ep.direction == UsbConstants.USB_DIR_OUT &&
                                            ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                                            claimed = iface
                                            out = ep
                                            break
                                        }
                                    }
                                    if (out != null) break
                                }
                                require(claimed != null && out != null) { "No supported USB printer or serial interface." }
                                require(connection.claimInterface(claimed, true)) { "Cannot claim USB printer interface." }
                                endpoint = out
                            }
                        }
                        connectedId = id
                        connectedMode = mode
                        emit("connected")
                        true
                    }
                }
                "disconnect" -> background(result) {
                    clearConnection()
                    emit("disconnected")
                    true
                }
                "write" -> {
                    val bytes = call.arguments as ByteArray
                    background(result) {
                        require(connectedId != null) { "Printer is disconnected." }
                        var offset = 0
                        while (offset < bytes.size) {
                            val chunk = bytes.copyOfRange(offset, minOf(offset + 4096, bytes.size))
                            val port = serial
                            val conn = usbConnection
                            val ep = endpoint
                            when {
                                port != null -> port.write(chunk, 5000)
                                output != null -> {
                                    val s = socket ?: error("Bluetooth socket closed.")
                                    val timeout = watchdog.schedule({
                                        try { s.close() } catch (_: Exception) {}
                                    }, 15, TimeUnit.SECONDS)
                                    try { output!!.write(chunk); output!!.flush() }
                                    finally { timeout.cancel(false) }
                                }
                                conn != null && ep != null -> {
                                    val count = conn.bulkTransfer(ep, chunk, chunk.size, 5000)
                                    require(count > 0) { "USB write failed; check the printer." }
                                    offset += count
                                    continue
                                }
                                else -> error("Printer is disconnected.")
                            }
                            offset += chunk.size
                        }
                        true
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("PRINTER_ERROR", e.message ?: "Printer request failed.", null)
        }
    }

    private fun clearConnection() {
        try { socket?.close() } catch (_: Exception) {}
        try { serial?.close() } catch (_: Exception) {}
        try { usbConnection?.close() } catch (_: Exception) {}
        socket = null
        output = null
        serial = null
        usbConnection = null
        endpoint = null
        connectedId = null
        connectedMode = null
        connectedUsbId = null
    }

    fun close() {
        closed = true
        channel.setMethodCallHandler(null)
        events.setStreamHandler(null)
        activity.unregisterReceiver(receiver)
        scanResult?.error("CLOSED", "Printer service closed.", null)
        permissionResult?.error("CLOSED", "Printer service closed.", null)
        usbResult?.error("CLOSED", "Printer service closed.", null)
        worker.execute { clearConnection() }
        worker.shutdown()
        watchdog.shutdown()
    }
}
