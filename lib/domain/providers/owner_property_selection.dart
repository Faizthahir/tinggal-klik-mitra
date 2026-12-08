import 'package:flutter/foundation.dart';

/// Kos aktif yang dipilih pemilik pada dashboard dan dipakai seluruh halaman.
class OwnerPropertySelection extends ChangeNotifier {
  String? _propertyId;
  String? _propertyName;

  String? get propertyId => _propertyId;
  String? get propertyName => _propertyName;

  void select({required String id, required String name}) {
    if (_propertyId == id && _propertyName == name) return;
    _propertyId = id;
    _propertyName = name;
    notifyListeners();
  }

  void selectFirstAvailable(List<Map<String, dynamic>> properties) {
    if (properties.isEmpty) {
      if (_propertyId != null || _propertyName != null) {
        _propertyId = null;
        _propertyName = null;
        notifyListeners();
      }
      return;
    }

    final current = properties.where(
      (property) => property['id']?.toString() == _propertyId,
    );
    if (current.isNotEmpty) {
      final row = current.first;
      final name = row['name']?.toString() ?? 'Kos tanpa nama';
      if (_propertyName != name) select(id: row['id'].toString(), name: name);
      return;
    }

    final first = properties.first;
    select(
      id: first['id'].toString(),
      name: first['name']?.toString() ?? 'Kos tanpa nama',
    );
  }
}
