import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../home/home_page.dart';
import '../chat/chat_page.dart';

/// Page serveur - Accepter une connexion entrante
class ServerPage extends ConsumerStatefulWidget {
  const ServerPage({super.key});

  @override
  ConsumerState<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends ConsumerState<ServerPage> {
  bool _isServerRunning = false;
  bool _isDiscoverable = false;
  String _statusMessage = 'Prêt à démarrer le serveur';

  Future<void> _startServer() async {
    final btService = ref.read(btServiceProvider);

    setState(() {
      _statusMessage = 'Démarrage du serveur...';
    });

    final success = await btService.startServer();

    if (!mounted) return;

    if (success) {
      setState(() {
        _isServerRunning = true;
        _statusMessage = 'Serveur RFCOMM actif - En attente de connexion...';
      });

      // Écouter les connexions de clients via le serveur natif
      btService.serverClientConnected.listen((clientInfo) {
        if (mounted) {
          final deviceName = clientInfo['name'] ?? 'Client';
          final deviceAddress = clientInfo['address'] ?? 'N/A';
          
          print('Navigation vers chat avec client: $deviceName ($deviceAddress)');
          
          // Un client s'est connecté, naviguer vers le chat
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ChatPage(
                deviceName: deviceName,
                deviceAddress: deviceAddress,
              ),
            ),
          );
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Serveur RFCOMM démarré!\n'
            'Les clients peuvent maintenant se connecter à cet appareil.',
          ),
          duration: Duration(seconds: 4),
        ),
      );
    } else {
      setState(() {
        _statusMessage = 'Échec du démarrage du serveur';
      });
    }
  }

  Future<void> _stopServer() async {
    final btService = ref.read(btServiceProvider);
    await btService.stopServer();

    if (!mounted) return;

    setState(() {
      _isServerRunning = false;
      _statusMessage = 'Serveur arrêté';
    });
  }

  Future<void> _makeDiscoverable() async {
    final btService = ref.read(btServiceProvider);

    setState(() {
      _statusMessage = 'Activation de la visibilité...';
    });

    final success = await btService.requestDiscoverable();

    if (!mounted) return;

    if (success) {
      setState(() {
        _isDiscoverable = true;
        _statusMessage = 'Appareil visible pour 2 minutes';
      });

      // Reset après 2 minutes
      Future.delayed(const Duration(seconds: 120), () {
        if (mounted) {
          setState(() {
            _isDiscoverable = false;
            if (_isServerRunning) {
              _statusMessage = 'Serveur actif - En attente de connexion...';
            }
          });
        }
      });
    } else {
      setState(() {
        _statusMessage = 'Échec de l\'activation de la visibilité';
      });
    }
  }

  @override
  void dispose() {
    if (_isServerRunning) {
      _stopServer();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mode Serveur'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.devices,
              size: 100,
              color: Colors.green,
            ),
            const SizedBox(height: 40),
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 40),
            if (!_isServerRunning) ...[
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: _startServer,
                  icon: const Icon(Icons.play_arrow, size: 28),
                  label: const Text(
                    'Démarrer le serveur',
                    style: TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: _stopServer,
                  icon: const Icon(Icons.stop, size: 28),
                  label: const Text(
                    'Arrêter le serveur',
                    style: TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: _isDiscoverable ? null : _makeDiscoverable,
                  icon: Icon(
                    _isDiscoverable ? Icons.visibility : Icons.visibility_off,
                    size: 28,
                  ),
                  label: Text(
                    _isDiscoverable
                        ? 'Appareil visible'
                        : 'Rendre visible',
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 40),
            const Card(
              color: Colors.blue,
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Icon(Icons.info, color: Colors.white),
                    SizedBox(height: 8),
                    Text(
                      'Instructions',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '1. Démarrez le serveur\n'
                      '2. Rendez l\'appareil visible\n'
                      '3. Sur l\'autre téléphone, utilisez le Mode Client\n'
                      '4. Le client doit scanner et se connecter à cet appareil',
                      style: TextStyle(color: Colors.white),
                      textAlign: TextAlign.left,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
