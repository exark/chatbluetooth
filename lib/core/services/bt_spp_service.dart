import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../models/bt_device.dart';
import '../models/chat_message.dart';

/// Service de gestion Bluetooth SPP (client + serveur)
class BtSppService {
  // UUID SPP standard pour RFCOMM
  static const String sppUuid = '00001101-0000-1000-8000-00805F9B34FB';

  final FlutterBluetoothSerial _bluetooth = FlutterBluetoothSerial.instance;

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
      return await _bluetooth.bondDeviceAtAddress(address) ?? false;
    } catch (e) {
      print('Erreur bondDevice: $e');
      return false;
    }
  }

  /// Connecte en mode client à un appareil
  Future<bool> connect(String address) async {
    try {
      // Ferme toute connexion existante
      await disconnect();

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

  /// Démarre le serveur SPP
  Future<bool> startServer() async {
    if (_isServerRunning) {
      return false;
    }

    try {
      await disconnect();

      _isServerRunning = true;

      // Note: flutter_bluetooth_serial ne supporte pas directement le serveur RFCOMM
      // On utilise une approche alternative : on écoute les connexions via le binding natif
      // Pour une vraie implémentation serveur, il faudrait un MethodChannel personnalisé
      
      // Alternative : on utilise la fonctionnalité de découvrabilité
      // et on attend qu'un client se connecte via l'API standard
      
      print('Mode serveur: En attente de connexion...');
      print('IMPORTANT: Le client doit initier la connexion vers cet appareil');
      
      return true;
    } catch (e) {
      print('Erreur startServer: $e');
      _isServerRunning = false;
      return false;
    }
  }

  /// Arrête le serveur
  Future<void> stopServer() async {
    _isServerRunning = false;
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
