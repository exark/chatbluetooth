# Chat Bluetooth SPP - Application Flutter Android

Application Flutter de chat en **Bluetooth Classique (SPP - Serial Port Profile)** permettant la communication bidirectionnelle entre deux téléphones Android sans connexion internet.

## 🎯 Fonctionnalités

- ✅ **Mode Client** : Scanner et se connecter à un appareil Bluetooth
- ✅ **Mode Serveur** : Accepter une connexion entrante d'un client
- ✅ **Chat bidirectionnel** : Échange de messages texte en temps réel (UTF-8)
- ✅ **Interface intuitive** : Bulles de chat alignées (local/remote)
- ✅ **Gestion des permissions** : Android 12+ (BLUETOOTH_SCAN, BLUETOOTH_CONNECT)
- ✅ **Reconnexion rapide** : Mémorisation du dernier appareil connecté
- ✅ **SPP RFCOMM** : UUID standard `00001101-0000-1000-8000-00805F9B34FB`

## 📱 Prérequis

- **Flutter SDK** : >= 3.22 (stable)
- **Dart SDK** : >= 3.9.2
- **Android** : Min SDK 21, Target/Compile SDK 34
- **2 téléphones Android réels** (pas d'émulateur pour Bluetooth classique)
- **Android 11-14** recommandé pour les tests

## 🏗️ Architecture

```
lib/
├── main.dart                      # Point d'entrée avec Riverpod
├── app.dart                       # Widget racine de l'app
├── core/
│   ├── models/
│   │   ├── bt_device.dart         # Modèle appareil Bluetooth
│   │   └── chat_message.dart      # Modèle message de chat
│   ├── services/
│   │   └── bt_spp_service.dart    # Service Bluetooth SPP (client + serveur)
│   └── storage/
│       └── prefs.dart             # Gestion SharedPreferences
└── features/
    ├── home/
    │   └── home_page.dart         # Page d'accueil (choix du mode)
    ├── scan/
    │   └── scan_page.dart         # Scanner et connecter (mode client)
    ├── server/
    │   └── server_page.dart       # Démarrer serveur (mode serveur)
    └── chat/
        └── chat_page.dart         # Interface de chat
```

## 🚀 Installation

### 1. Cloner et installer les dépendances

```bash
cd chatbluetooth
flutter pub get
```

### 2. Vérifier les configurations Android

Les fichiers suivants sont déjà configurés :

**android/app/build.gradle.kts** :
- `compileSdk = 34`
- `minSdk = 21`
- `targetSdk = 34`

**android/app/src/main/AndroidManifest.xml** :
- Permissions Bluetooth pour Android 12+
- Permissions de localisation pour anciennes versions Android
- Feature Bluetooth requis

### 3. Compiler et installer

```bash
# Connecter votre téléphone Android en mode développeur USB
flutter run -d <device_id>

# Ou builder un APK
flutter build apk --release
```

## 🧪 Scénario de test sur 2 téléphones

### Configuration initiale

**Téléphone A** et **Téléphone B** doivent avoir :
- Bluetooth activé
- L'application installée
- Permissions accordées

### Test complet : Mode Serveur + Mode Client

#### Sur Téléphone A (Serveur)

1. **Lancer l'app** et choisir **"Mode Serveur"**
2. **Démarrer le serveur** (bouton vert)
3. **Rendre visible** l'appareil (bouton orange) - Durée : 2 minutes
4. L'écran affiche : *"Serveur actif - En attente de connexion..."*

#### Sur Téléphone B (Client)

1. **Lancer l'app** et choisir **"Mode Client"**
2. **Scanner** les appareils (bouton ↻)
3. **Sélectionner** le Téléphone A dans la liste
4. **Connecter** (bouton "Connecter")
5. Si l'appareil n'est pas appairé, accepter l'appairage sur les deux téléphones

#### Communication bidirectionnelle

Une fois connectés, les deux téléphones sont automatiquement redirigés vers la **page de chat** :

1. **Téléphone A** : Envoyer "Bonjour depuis A"
2. **Téléphone B** : Recevoir le message (bulle grise à gauche)
3. **Téléphone B** : Envoyer "Salut depuis B"
4. **Téléphone A** : Recevoir le message (bulle grise à gauche)

Les messages s'affichent en temps réel avec :
- **Bulles bleues** (droite) : messages envoyés
- **Bulles grises** (gauche) : messages reçus
- **Horodatage** : heure d'envoi/réception

### Test de reconnexion

1. **Déconnecter** (bouton X en haut à droite)
2. Retourner sur la page **Scan** (Mode Client)
3. Cliquer sur **"Reconnecter"** (carte bleue en haut)
4. La connexion se rétablit automatiquement avec le dernier appareil

## ⚙️ Dépendances

```yaml
dependencies:
  flutter_bluetooth_serial: ^0.4.0  # Bluetooth Classique SPP
  flutter_riverpod: ^2.6.1          # State management
  shared_preferences: ^2.3.3        # Stockage local
  permission_handler: ^11.3.1       # Permissions Android
```

## 🔧 Implémentation technique

### Mode Serveur RFCOMM Natif

L'application utilise un **serveur RFCOMM natif Android** via MethodChannel :
- ✅ **BluetoothServerSocket natif** : Vrai serveur RFCOMM qui écoute les connexions entrantes
- ✅ **UUID SPP standard** : `00001101-0000-1000-8000-00805F9B34FB`
- ✅ **Callbacks Flutter** : Le serveur notifie Flutter quand un client se connecte
- ✅ **Connexion automatique** : Après détection du client, l'app établit la connexion bidirectionnelle

### Architecture hybride

- **Mode Client** : Utilise `flutter_bluetooth_serial` pour scanner et se connecter
- **Mode Serveur** : Utilise le code Kotlin natif (`BluetoothServerHelper.kt`) via MethodChannel
- **Communication** : Les deux modes utilisent `BluetoothConnection` pour échanger des messages

## 📝 Permissions Android

### Android 12+ (API 31+)

- `BLUETOOTH_SCAN` : Scanner les appareils
- `BLUETOOTH_CONNECT` : Se connecter aux appareils
- `BLUETOOTH_ADVERTISE` : Rendre l'appareil visible

### Android < 12 (API < 31)

- `BLUETOOTH` : Gérer Bluetooth
- `BLUETOOTH_ADMIN` : Activer/désactiver Bluetooth
- `ACCESS_FINE_LOCATION` : Requis pour la découverte Bluetooth

Les permissions sont demandées automatiquement au lancement de chaque mode.

## 🐛 Dépannage

### Connexion impossible

1. Vérifier que le Bluetooth est activé sur les deux appareils
2. Vérifier que les permissions sont accordées
3. Tenter d'appairer manuellement dans les paramètres Android
4. Redémarrer l'application
5. Vider le cache Bluetooth (Paramètres > Apps > Bluetooth > Vider le cache)

### Messages non reçus

1. Vérifier que la connexion est active (statut "Connecté")
2. Vérifier les logs avec `flutter logs`
3. Réessayer la connexion

### Erreur de scan

1. Vérifier les permissions de localisation (requises sur Android < 12)
2. Activer la localisation dans les paramètres Android
3. Relancer le scan

## 📚 Ressources

- [flutter_bluetooth_serial](https://pub.dev/packages/flutter_bluetooth_serial)
- [Bluetooth SPP Profile](https://www.bluetooth.com/specifications/specs/serial-port-profile-1-2/)
- [Android Bluetooth Guide](https://developer.android.com/guide/topics/connectivity/bluetooth)
- [Riverpod Documentation](https://riverpod.dev)

## ✅ Critères d'acceptation

- [x] L'app démarre sur Android 11-14
- [x] Les permissions sont demandées au bon moment
- [x] Le serveur peut être démarré et rendu visible
- [x] Le client peut scanner et voir les appareils
- [x] La connexion s'établit entre client et serveur
- [x] Les messages sont envoyés et reçus dans les deux sens
- [x] L'UI affiche les messages en bulles (local/remote)
- [x] Le scan s'arrête en quittant l'écran
- [x] La reconnexion rapide fonctionne

## 📄 Licence

Ce projet est fourni à des fins éducatives et de démonstration.

---

**Développé avec Flutter 💙 pour Android**
