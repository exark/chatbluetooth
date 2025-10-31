import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/bt_device.dart';
import '../../core/storage/prefs.dart';
import '../home/home_page.dart';
import '../chat/chat_page.dart';

/// Page de scan et connexion (mode client)
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends ConsumerState<ScanPage> {
  List<BtDevice> _bondedDevices = [];
  List<BtDevice> _discoveredDevices = [];
  bool _isScanning = false;
  String? _statusMessage;
  PrefsService? _prefs;

  @override
  void initState() {
    super.initState();
    _initPrefs();
    _loadBondedDevices();
    _setupListeners();
  }

  Future<void> _initPrefs() async {
    _prefs = await PrefsService.init();
    setState(() {});
  }

  void _setupListeners() {
    final btService = ref.read(btServiceProvider);

    btService.isScanning.listen((scanning) {
      if (mounted) {
        setState(() {
          _isScanning = scanning;
        });
      }
    });

    btService.devices.listen((devices) {
      if (mounted) {
        setState(() {
          _discoveredDevices = devices;
        });
      }
    });
  }

  Future<void> _loadBondedDevices() async {
    final btService = ref.read(btServiceProvider);
    final devices = await btService.getBondedDevices();
    setState(() {
      _bondedDevices = devices;
    });
  }

  Future<void> _startScan() async {
    final btService = ref.read(btServiceProvider);
    setState(() {
      _statusMessage = 'Scan en cours...';
      _discoveredDevices.clear();
    });
    await btService.startScan();
  }

  Future<void> _stopScan() async {
    final btService = ref.read(btServiceProvider);
    await btService.stopScan();
    setState(() {
      _statusMessage = null;
    });
  }

  Future<void> _connectToDevice(BtDevice device) async {
    final btService = ref.read(btServiceProvider);

    // Vérifier si l'appareil est déjà appairé
    final isBonded = await btService.isDeviceBonded(device.address);
    
    setState(() {
      if (!isBonded) {
        _statusMessage = 'Appairage avec ${device.name}...\nAcceptez la demande sur les deux appareils';
      } else {
        _statusMessage = 'Connexion à ${device.name}...';
      }
    });

    // La méthode connect gère automatiquement l'appairage si nécessaire
    final success = await btService.connect(device.address);

    if (!mounted) return;

    if (success) {
      // Sauvegarder le dernier appareil
      await _prefs?.saveLastDevice(device.address, device.name);

      setState(() {
        _statusMessage = null;
      });

      // Naviguer vers le chat
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(
            deviceName: device.name,
            deviceAddress: device.address,
          ),
        ),
      );
    } else {
      setState(() {
        _statusMessage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Échec de la connexion.\nVérifiez que l\'appairage a réussi.'),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _reconnectToLast() async {
    if (_prefs == null) return;

    final address = _prefs!.getLastDeviceAddress();
    final name = _prefs!.getLastDeviceName();

    if (address != null && name != null) {
      final device = BtDevice(name: name, address: address, bonded: true);
      await _connectToDevice(device);
    }
  }

  @override
  void dispose() {
    _stopScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lastAddress = _prefs?.getLastDeviceAddress();
    final lastName = _prefs?.getLastDeviceName();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mode Client - Scanner'),
        actions: [
          if (_isScanning)
            IconButton(
              icon: const Icon(Icons.stop),
              onPressed: _stopScan,
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _startScan,
            ),
        ],
      ),
      body: Column(
        children: [
          // Reconnexion rapide
          if (lastAddress != null && lastName != null)
            Card(
              margin: const EdgeInsets.all(8),
              color: Colors.blue.shade50,
              child: ListTile(
                leading: const Icon(Icons.history, color: Colors.blue),
                title: Text('Reconnexion: $lastName'),
                subtitle: Text(lastAddress),
                trailing: ElevatedButton(
                  onPressed: _reconnectToLast,
                  child: const Text('Reconnecter'),
                ),
              ),
            ),

          // Statut
          if (_statusMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.amber.shade100,
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),

          // Liste des appareils
          Expanded(
            child: ListView(
              children: [
                // Appareils appairés
                if (_bondedDevices.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Appareils appairés',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ..._bondedDevices.map((device) => _buildDeviceCard(device, true)),
                ],

                // Appareils découverts
                if (_discoveredDevices.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Appareils découverts',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ..._discoveredDevices.map((device) => _buildDeviceCard(device, false)),
                ],

                // Indication si vide
                if (_bondedDevices.isEmpty && _discoveredDevices.isEmpty && !_isScanning)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'Aucun appareil trouvé.\nAppuyez sur ↻ pour scanner.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceCard(BtDevice device, bool isBonded) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: Icon(
          isBonded ? Icons.bluetooth_connected : Icons.bluetooth,
          color: isBonded ? Colors.blue : Colors.grey,
        ),
        title: Text(device.name),
        subtitle: Text(device.address),
        trailing: ElevatedButton(
          onPressed: () => _connectToDevice(device),
          child: const Text('Connecter'),
        ),
      ),
    );
  }
}
