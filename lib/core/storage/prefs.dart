import 'package:shared_preferences/shared_preferences.dart';

/// Service de gestion des préférences (dernier appareil connecté, etc.)
class PrefsService {
  static const String _keyLastDevice = 'last_device_address';
  static const String _keyLastDeviceName = 'last_device_name';

  final SharedPreferences _prefs;

  PrefsService(this._prefs);

  /// Récupère l'adresse du dernier appareil connecté
  String? getLastDeviceAddress() {
    return _prefs.getString(_keyLastDevice);
  }

  /// Récupère le nom du dernier appareil connecté
  String? getLastDeviceName() {
    return _prefs.getString(_keyLastDeviceName);
  }

  /// Sauvegarde le dernier appareil connecté
  Future<void> saveLastDevice(String address, String name) async {
    await _prefs.setString(_keyLastDevice, address);
    await _prefs.setString(_keyLastDeviceName, name);
  }

  /// Efface le dernier appareil connecté
  Future<void> clearLastDevice() async {
    await _prefs.remove(_keyLastDevice);
    await _prefs.remove(_keyLastDeviceName);
  }

  /// Initialise le service de préférences
  static Future<PrefsService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsService(prefs);
  }
}
