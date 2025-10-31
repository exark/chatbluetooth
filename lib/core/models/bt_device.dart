/// Modèle représentant un appareil Bluetooth
class BtDevice {
  final String name;
  final String address;
  final bool bonded;

  BtDevice({
    required this.name,
    required this.address,
    required this.bonded,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BtDevice &&
          runtimeType == other.runtimeType &&
          address == other.address;

  @override
  int get hashCode => address.hashCode;

  @override
  String toString() => 'BtDevice(name: $name, address: $address, bonded: $bonded)';
}
