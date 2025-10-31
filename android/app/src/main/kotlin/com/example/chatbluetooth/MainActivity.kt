package com.example.chatbluetooth

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.chatbluetooth/rfcomm_server"
    private var serverHelper: BluetoothServerHelper? = null
    private var methodChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startRfcommServer" -> {
                    startRfcommServer(result)
                }
                "stopRfcommServer" -> {
                    stopRfcommServer(result)
                }
                "sendDataViaServer" -> {
                    val data = call.argument<String>("data")
                    if (data != null) {
                        val success = serverHelper?.sendData(data) ?: false
                        result.success(success)
                    } else {
                        result.error("INVALID_ARGUMENT", "Data cannot be null", null)
                    }
                }
                "isServerConnected" -> {
                    val connected = serverHelper?.isConnected() ?: false
                    result.success(connected)
                }
                "getConnectedDeviceAddress" -> {
                    val address = serverHelper?.getClientSocket()?.remoteDevice?.address
                    result.success(address)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun startRfcommServer(result: MethodChannel.Result) {
        val bluetoothManager = getSystemService(BLUETOOTH_SERVICE) as? BluetoothManager
        val bluetoothAdapter = bluetoothManager?.adapter

        if (bluetoothAdapter == null || !bluetoothAdapter.isEnabled) {
            result.error("BLUETOOTH_ERROR", "Bluetooth non disponible", null)
            return
        }

        serverHelper = BluetoothServerHelper()
        
        serverHelper?.onClientConnected = { socket ->
            activity.runOnUiThread {
                val deviceName = socket.remoteDevice.name ?: "Inconnu"
                val deviceAddress = socket.remoteDevice.address
                
                methodChannel?.invokeMethod("onClientConnected", mapOf(
                    "name" to deviceName,
                    "address" to deviceAddress
                ))
            }
        }
        
        serverHelper?.onError = { error ->
            activity.runOnUiThread {
                methodChannel?.invokeMethod("onServerError", error)
            }
        }
        
        serverHelper?.onDataReceived = { data ->
            activity.runOnUiThread {
                methodChannel?.invokeMethod("onDataReceived", data)
            }
        }

        val success = serverHelper?.startServer(bluetoothAdapter) ?: false
        
        if (success) {
            result.success(true)
        } else {
            result.error("SERVER_ERROR", "Échec du démarrage du serveur", null)
        }
    }

    private fun stopRfcommServer(result: MethodChannel.Result) {
        serverHelper?.stopServer()
        serverHelper = null
        result.success(true)
    }

    override fun onDestroy() {
        serverHelper?.stopServer()
        super.onDestroy()
    }
}
