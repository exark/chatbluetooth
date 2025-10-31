import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../scan/scan_page.dart';
import '../server/server_page.dart';
import '../../core/services/bt_spp_service.dart';

/// Provider pour le service Bluetooth
final btServiceProvider = Provider<BtSppService>((ref) {
  final service = BtSppService();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Page d'accueil - Sélection du rôle (Client ou Serveur)
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _checkPermissions(BuildContext context) async {
    // Demande des permissions Bluetooth pour Android 12+
    if (await Permission.bluetoothScan.isDenied) {
      await Permission.bluetoothScan.request();
    }
    if (await Permission.bluetoothConnect.isDenied) {
      await Permission.bluetoothConnect.request();
    }
    if (await Permission.bluetoothAdvertise.isDenied) {
      await Permission.bluetoothAdvertise.request();
    }
    // Location pour les anciennes versions Android
    if (await Permission.location.isDenied) {
      await Permission.location.request();
    }
  }

  Future<void> _checkBluetoothAndNavigate(
    BuildContext context,
    WidgetRef ref,
    Widget destination,
  ) async {
    final btService = ref.read(btServiceProvider);

    // Vérifier les permissions
    await _checkPermissions(context);

    // Vérifier si le Bluetooth est activé
    final isEnabled = await btService.isBluetoothEnabled();
    if (!isEnabled) {
      if (!context.mounted) return;
      final shouldEnable = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Bluetooth désactivé'),
          content: const Text('Voulez-vous activer le Bluetooth ?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Non'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Oui'),
            ),
          ],
        ),
      );

      if (shouldEnable == true) {
        await btService.requestEnable();
      } else {
        return;
      }
    }

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Bluetooth SPP'),
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.bluetooth,
                size: 100,
                color: Colors.blue,
              ),
              const SizedBox(height: 40),
              const Text(
                'Choisissez un mode',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: () => _checkBluetoothAndNavigate(
                    context,
                    ref,
                    const ScanPage(),
                  ),
                  icon: const Icon(Icons.search, size: 28),
                  label: const Text(
                    'Mode Client',
                    style: TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: () => _checkBluetoothAndNavigate(
                    context,
                    ref,
                    const ServerPage(),
                  ),
                  icon: const Icon(Icons.devices, size: 28),
                  label: const Text(
                    'Mode Serveur',
                    style: TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              const Text(
                'Client: Scanner et se connecter à un appareil',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 8),
              const Text(
                'Serveur: Accepter une connexion entrante',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
