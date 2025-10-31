package com.example.chatbluetooth

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.util.Log
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID

class BluetoothServerHelper {
    companion object {
        private const val TAG = "BtServerHelper"
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
        private const val SERVICE_NAME = "ChatBluetoothSPP"
    }

    private var serverSocket: BluetoothServerSocket? = null
    private var clientSocket: BluetoothSocket? = null
    private var acceptThread: Thread? = null
    private var isRunning = false

    var onClientConnected: ((BluetoothSocket) -> Unit)? = null
    var onError: ((String) -> Unit)? = null
    var onDataReceived: ((String) -> Unit)? = null
    
    private var readThread: Thread? = null
    private var outputStream: OutputStream? = null
    private var inputStream: InputStream? = null

    fun startServer(bluetoothAdapter: BluetoothAdapter?): Boolean {
        if (bluetoothAdapter == null || !bluetoothAdapter.isEnabled) {
            onError?.invoke("Bluetooth non disponible ou désactivé")
            return false
        }

        try {
            // Créer le serveur RFCOMM
            serverSocket = bluetoothAdapter.listenUsingRfcommWithServiceRecord(
                SERVICE_NAME,
                SPP_UUID
            )

            isRunning = true

            // Thread pour accepter les connexions
            acceptThread = Thread {
                Log.d(TAG, "Serveur RFCOMM démarré, en attente de connexion...")
                
                while (isRunning) {
                    try {
                        // Bloquer jusqu'à ce qu'un client se connecte
                        val socket = serverSocket?.accept()
                        
                        if (socket != null && isRunning) {
                            Log.d(TAG, "Client connecté : ${socket.remoteDevice.name}")
                            clientSocket = socket
                            
                            // Initialiser les streams
                            try {
                                outputStream = socket.outputStream
                                inputStream = socket.inputStream
                                startReadingData()
                            } catch (e: IOException) {
                                Log.e(TAG, "Erreur initialisation streams", e)
                            }
                            
                            onClientConnected?.invoke(socket)
                            
                            // Fermer le serveur après la première connexion
                            serverSocket?.close()
                            break
                        }
                    } catch (e: IOException) {
                        if (isRunning) {
                            Log.e(TAG, "Erreur acceptation connexion", e)
                            onError?.invoke("Erreur lors de l'acceptation: ${e.message}")
                        }
                        break
                    }
                }
            }
            acceptThread?.start()
            
            return true
        } catch (e: IOException) {
            Log.e(TAG, "Erreur démarrage serveur", e)
            onError?.invoke("Erreur démarrage serveur: ${e.message}")
            return false
        }
    }

    private fun startReadingData() {
        readThread = Thread {
            val buffer = ByteArray(1024)
            var bytes: Int
            
            try {
                while (isRunning && inputStream != null) {
                    bytes = inputStream!!.read(buffer)
                    if (bytes > 0) {
                        val data = String(buffer, 0, bytes, Charsets.UTF_8)
                        Log.d(TAG, "Données reçues: $data")
                        onDataReceived?.invoke(data)
                    }
                }
            } catch (e: IOException) {
                if (isRunning) {
                    Log.e(TAG, "Erreur lecture données", e)
                    onError?.invoke("Connexion perdue")
                }
            }
        }
        readThread?.start()
    }

    fun sendData(data: String): Boolean {
        return try {
            outputStream?.write(data.toByteArray(Charsets.UTF_8))
            outputStream?.flush()
            Log.d(TAG, "Données envoyées: $data")
            true
        } catch (e: IOException) {
            Log.e(TAG, "Erreur envoi données", e)
            false
        }
    }

    fun stopServer() {
        isRunning = false
        
        readThread?.interrupt()
        readThread = null
        
        try {
            inputStream?.close()
            inputStream = null
        } catch (e: IOException) {
            Log.e(TAG, "Erreur fermeture input stream", e)
        }
        
        try {
            outputStream?.close()
            outputStream = null
        } catch (e: IOException) {
            Log.e(TAG, "Erreur fermeture output stream", e)
        }
        
        try {
            clientSocket?.close()
            clientSocket = null
        } catch (e: IOException) {
            Log.e(TAG, "Erreur fermeture client socket", e)
        }
        
        try {
            serverSocket?.close()
            serverSocket = null
        } catch (e: IOException) {
            Log.e(TAG, "Erreur fermeture server socket", e)
        }
        
        acceptThread?.interrupt()
        acceptThread = null
        
        Log.d(TAG, "Serveur arrêté")
    }

    fun getClientSocket(): BluetoothSocket? = clientSocket
    fun isConnected(): Boolean = clientSocket?.isConnected ?: false
}
