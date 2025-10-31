import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../models/bt_device.dart';
import '../models/chat_message.dart';

/// Service de gestion Bluetooth SPP (client + serveur)
class BtSppService {
  // UUID SPP standard pour RFCOMM
  static const String sppUuid = '00001101-0000-1000-8000-00805F9B34FB';

  final FlutterBluetoothSerial _bluetooth = FlutterBluetoothSerial.instance;
  
  // MethodChannel pour le serveur RFCOMM natif
  static const _nativeChannel = MethodChannel('com.example.chatbluetooth/rfcomm_server');
  
  // Callback pour connexion client
  final _serverClientConnectedController = StreamController<Map<String, String>>.broadcast();
  Stream<Map<String, String>> get serverClientConnected => _serverClientConnectedController.stream;

  // Scan
  final _isScanning = StreamController<bool>.broadcast();
  final _devicesController = StreamController<List<BtDevice>>.broadcast();
  StreamSubscription<BluetoothDiscoveryResult>? _scanSubscription;
  final List<BtDevice> _discoveredDevices = [];

  // Connexion active
  BluetoothConnection? _connection;
  StreamSubscription<Uint8List>? _dataSubscription;

  // Serveur
  bool _isServerRunning = false;
  bool _isServerMode = false; // true si on est en mode serveur natif
  StreamSubscription? _serverSubscription;

  // Messages
  final _messagesController = StreamController<ChatMessage>.broadcast();
  final StringBuffer _receiveBuffer = StringBuffer();

  // État de connexion
  final _connectionStateController = StreamController<bool>.broadcast();

  // Getters pour les streams
  Stream<bool> get isScanning => _isScanning.stream;
  Stream<List<BtDevice>> get devices => _devicesController.stream;
  Stream<ChatMessage> get messages => _messagesController.stream;
  Stream<bool> get isConnected => _connectionStateController.stream;

  bool get hasActiveConnection => _connection != null && _connection!.isConnected;

  /// Vérifie si le Bluetooth est activé
  Future<bool> isBluetoothEnabled() async {
    return await _bluetooth.isEnabled ?? false;
  }

  /// Active le Bluetooth
  Future<bool?> requestEnable() async {
    return await _bluetooth.requestEnable();
  }

  /// Récupère les appareils appairés
  Future<List<BtDevice>> getBondedDevices() async {
    try {
      final bondedDevices = await _bluetooth.getBondedDevices();
      return bondedDevices.map((d) => BtDevice(
        name: d.name ?? 'Inconnu',
        address: d.address,
        bonded: true,
      )).toList();
    } catch (e) {
      print('Erreur getBondedDevices: $e');
      return [];
    }
  }

  /// Démarre le scan des appareils Bluetooth
  Future<void> startScan() async {
    if (_scanSubscription != null) {
      await stopScan();
    }

    _discoveredDevices.clear();
    _isScanning.add(true);

    try {
      _scanSubscription = _bluetooth.startDiscovery().listen((result) {
        final device = BtDevice(
          name: result.device.name ?? 'Inconnu',
          address: result.device.address,
          bonded: result.device.isBonded,
        );

        if (!_discoveredDevices.any((d) => d.address == device.address)) {
          _discoveredDevices.add(device);
          _devicesController.add(List.from(_discoveredDevices));
        }
      }, onDone: () {
        _isScanning.add(false);
      }, onError: (error) {
        print('Erreur scan: $error');
        _isScanning.add(false);
      });
    } catch (e) {
      print('Erreur startScan: $e');
      _isScanning.add(false);
    }
  }

  /// Arrête le scan
  Future<void> stopScan() async {
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    _isScanning.add(false);
  }

  /// Tente d'appairer avec un appareil
  Future<bool> bondDevice(String address) async {
    try {
      final bonded = await _bluetooth.bondDeviceAtAddress(address) ?? false;
      if (bonded) {
        // Attendre que l'appairage soit complètement terminé
        print('Attente de 5 secondes pour finaliser l\'appairage...');
        await Future.delayed(const Duration(seconds: 5));
      }
      return bonded;
    } catch (e) {
      print('Erreur bondDevice: $e');
      return false;
    }
  }

  /// Vérifie si un appareil est déjà appairé
  Future<bool> isDeviceBonded(String address) async {
    try {
      final bondedDevices = await _bluetooth.getBondedDevices();
      return bondedDevices.any((device) => device.address == address);
    } catch (e) {
      print('Erreur isDeviceBonded: $e');
      return false;
    }
  }

  /// Connecte en mode client à un appareil (sans appairage)
  Future<bool> connectDirect(String address) async {
    try {
      // Ferme toute connexion existante
      await disconnect();

      // Attendre un petit délai pour s'assurer que la déconnexion est complète
      await Future.delayed(const Duration(milliseconds: 500));

      // Connexion SPP
      _connection = await BluetoothConnection.toAddress(address);
      
      if (_connection != null && _connection!.isConnected) {
        _setupDataListener();
        _connectionStateController.add(true);
        return true;
      }
      return false;
    } catch (e) {
      print('Erreur connect: $e');
      _connectionStateController.add(false);
      return false;
    }
  }

  /// Connecte en mode client à un appareil (avec appairage si nécessaire)
  Future<bool> connect(String address) async {
    try {
      // Vérifier si l'appareil est déjà appairé
      final isBonded = await isDeviceBonded(address);
      
      if (!isBonded) {
        print('Appareil non appairé, lancement de l\'appairage...');
        final bondSuccess = await bondDevice(address);
        if (!bondSuccess) {
          print('Échec de l\'appairage');
          return false;
        }
        print('Appairage réussi, attente avant connexion...');
        // Attendre un peu plus longtemps après un nouvel appairage
        await Future.delayed(const Duration(seconds: 3));
      }

      // Connexion directe
      return await connectDirect(address);
    } catch (e) {
      print('Erreur connect: $e');
      _connectionStateController.add(false);
      return false;
    }
  }

  /// Configure le listener pour les callbacks natifs du serveur
  void _setupNativeServerCallbacks() {
    _nativeChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onClientConnected':
          final args = call.arguments as Map;
          final deviceName = args['name'] as String;
          final deviceAddress = args['address'] as String;
          
          print('Client connecté : $deviceName ($deviceAddress)');
          
          // Activer le mode serveur pour utiliser la communication native
          _isServerMode = true;
          _connectionStateController.add(true);
          
          _serverClientConnectedController.add({
            'name': deviceName,
            'address': deviceAddress,
          });
          break;
          
        case 'onDataReceived':
          final data = call.arguments as String;
          print('Données reçues via serveur: $data');
          _handleReceivedData(data);
          break;
          
        case 'onServerError':
          final error = call.arguments as String;
          print('Erreur serveur natif: $error');
          _isServerRunning = false;
          _isServerMode = false;
          _connectionStateController.add(false);
          break;
      }
    });
  }
  
  /// Traite les données reçues (serveur ou client)
  void _handleReceivedData(String data) {
    _receiveBuffer.write(data);
    final lines = _receiveBuffer.toString().split('\n');
    
    // Traiter toutes les lignes complètes (sauf la dernière qui peut être incomplète)
    for (int i = 0; i < lines.length - 1; i++) {
      final line = lines[i].trim();
      if (line.isNotEmpty) {
        print('Message reçu: $line');
        _messagesController.add(ChatMessage(
          text: line,
          isLocal: false,
        ));
      }
    }
    
    // Garder la dernière ligne incomplète dans le buffer
    _receiveBuffer.clear();
    _receiveBuffer.write(lines.last);
  }

  /// Démarre le serveur RFCOMM natif
  Future<bool> startServer() async {
    if (_isServerRunning) {
      return false;
    }

    try {
      await disconnect();
      
      // Configurer les callbacks
      _setupNativeServerCallbacks();

      // Démarrer le serveur RFCOMM natif via MethodChannel
      final result = await _nativeChannel.invokeMethod('startRfcommServer');
      
      if (result == true) {
        _isServerRunning = true;
        print('Serveur RFCOMM natif démarré avec succès');
        return true;
      } else {
        print('Échec du démarrage du serveur RFCOMM natif');
        return false;
      }
    } catch (e) {
      print('Erreur startServer: $e');
      _isServerRunning = false;
      return false;
    }
  }

  /// Arrête le serveur
  Future<void> stopServer() async {
    _isServerRunning = false;
    _isServerMode = false;
    
    try {
      // Arrêter le serveur RFCOMM natif
      await _nativeChannel.invokeMethod('stopRfcommServer');
    } catch (e) {
      print('Erreur lors de l\'arrêt du serveur: $e');
    }
    
    await _serverSubscription?.cancel();
    _serverSubscription = null;
    await disconnect();
  }

  /// Rend l'appareil découvrable
  Future<bool> requestDiscoverable() async {
    try {
      // Note: requestDiscoverable utilise la durée système par défaut (généralement 120s)
      final result = await _bluetooth.requestDiscoverable(120);
      return result != null && result > 0;
    } catch (e) {
      print('Erreur requestDiscoverable: $e');
      return false;
    }
  }

  /// Configure l'écoute des données reçues
  void _setupDataListener() {
    _dataSubscription = _connection!.input!.listen(
      (Uint8List data) {
        try {
          final text = utf8.decode(data);
          _receiveBuffer.write(text);

          // Traiter les messages ligne par ligne (séparés par \n)
          String bufferContent = _receiveBuffer.toString();
          while (bufferContent.contains('\n')) {
            final index = bufferContent.indexOf('\n');
            final message = bufferContent.substring(0, index).trim();
            bufferContent = bufferContent.substring(index + 1);

            if (message.isNotEmpty) {
              _messagesController.add(ChatMessage(
                text: message,
                isLocal: false,
              ));
            }
          }
          _receiveBuffer.clear();
          _receiveBuffer.write(bufferContent);
        } catch (e) {
          print('Erreur décodage données: $e');
        }
      },
      onDone: () {
        print('Connexion fermée');
        _connectionStateController.add(false);
        disconnect();
      },
      onError: (error) {
        print('Erreur connexion: $error');
        _connectionStateController.add(false);
        disconnect();
      },
    );
  }

  /// Envoie un message texte
  Future<bool> sendText(String text) async {
    // Si on est en mode serveur natif, utiliser le MethodChannel
    if (_isServerMode) {
      try {
        final message = '$text\n';
        final result = await _nativeChannel.invokeMethod('sendDataViaServer', {
          'data': message,
        });
        
        if (result == true) {
          // Ajoute le message envoyé au stream
          _messagesController.add(ChatMessage(
            text: text,
            isLocal: true,
          ));
          return true;
        }
        return false;
      } catch (e) {
        print('Erreur sendText (serveur): $e');
        return false;
      }
    }
    
    // Mode client: utiliser BluetoothConnection
    if (_connection == null || !_connection!.isConnected) {
      print('Pas de connexion active');
      return false;
    }

    try {
      // Ajoute un retour à la ligne pour délimiter les messages
      final message = '$text\n';
      _connection!.output.add(utf8.encode(message));
      await _connection!.output.allSent;

      // Ajoute le message envoyé au stream
      _messagesController.add(ChatMessage(
        text: text,
        isLocal: true,
      ));

      return true;
    } catch (e) {
      print('Erreur sendText: $e');
      return false;
    }
  }

  /// Déconnecte la connexion active
  Future<void> disconnect() async {
    await _dataSubscription?.cancel();
    _dataSubscription = null;

    if (_connection != null) {
      await _connection!.close();
      _connection = null;
    }
    
    _isServerMode = false;
    _connectionStateController.add(false);
    _receiveBuffer.clear();
  }

  /// Nettoie les ressources
  void dispose() {
    stopScan();
    stopServer();
    disconnect();
    _isScanning.close();
    _devicesController.close();
    _messagesController.close();
    _connectionStateController.close();
  }
}
