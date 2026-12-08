import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../domain/models/property.dart';

abstract interface class PropertyRepository {
  Future<List<Property>> search({
    String query = '',
    int? maxPrice,
    String? type,
  });
  Future<void> toggleFavorite(String propertyId);
}

class DemoPropertyRepository implements PropertyRepository {
  static const _items = <Property>[
    Property(
      id: 'unp-1',
      roomId: 'room-unp-1',
      name: 'Kost Mentari Air Tawar',
      address: 'Jl. Belibis, Air Tawar Barat',
      district: 'Padang Utara',
      type: 'putri',
      monthlyPrice: 850000,
      rating: 4.8,
      facilities: ['WiFi', 'AC', 'Parkir'],
      description:
          'Kos nyaman, akses mudah ke UNP dan pusat kuliner Air Tawar.',
    ),
    Property(
      id: 'unand-1',
      roomId: 'room-unand-1',
      name: 'Pondok Andalas Residence',
      address: 'Jl. Limau Manis, Koto Lua',
      district: 'Pauh',
      type: 'campur',
      monthlyPrice: 700000,
      rating: 4.6,
      facilities: ['WiFi', 'Dapur', 'Laundry'],
      description: 'Pilihan kos dekat kampus UNAND dengan suasana tenang.',
    ),
    Property(
      id: 'uin-1',
      roomId: 'room-uin-1',
      name: 'Kost Imam Bonjol',
      address: 'Jl. M. Yunus, Lubuk Lintah',
      district: 'Kuranji',
      type: 'putra',
      monthlyPrice: 600000,
      rating: 4.4,
      facilities: ['WiFi', 'KM dalam', 'Parkir'],
      description: 'Kamar terawat dengan akses dekat kampus UIN Imam Bonjol.',
    ),
  ];
  @override
  Future<List<Property>> search({
    String query = '',
    int? maxPrice,
    String? type,
  }) async {
    if (query.trim().isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final history = prefs.getStringList('guest_search_history') ?? [];
      await prefs.setStringList(
        'guest_search_history',
        [
          query.trim(),
          ...history.where((item) => item != query.trim()),
        ].take(12).toList(),
      );
    }
    final q = query.trim().toLowerCase();
    return _items
        .where(
          (p) =>
              (q.isEmpty ||
                  '${p.name} ${p.address} ${p.district}'.toLowerCase().contains(
                    q,
                  )) &&
              (maxPrice == null || p.monthlyPrice <= maxPrice) &&
              (type == null || p.type == type),
        )
        .toList();
  }

  @override
  Future<void> toggleFavorite(String propertyId) async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = prefs.getStringList('demo_favorites') ?? [];
    if (favorites.contains(propertyId)) {
      favorites.remove(propertyId);
    } else {
      favorites.add(propertyId);
    }
    await prefs.setStringList('demo_favorites', favorites);
  }
}

class SupabasePropertyRepository implements PropertyRepository {
  SupabasePropertyRepository(this.client);
  final SupabaseClient client;
  factory SupabasePropertyRepository.create() =>
      SupabasePropertyRepository(Supabase.instance.client);
  @override
  Future<List<Property>> search({
    String query = '',
    int? maxPrice,
    String? type,
  }) async {
    final safeQuery = query.trim().replaceAll(RegExp(r'[,()"]'), ' ');
    var request = client
        .from('public_properties')
        .select(
          'id,name,address,district,property_type,rating,description,location',
        );
    if (safeQuery.isNotEmpty)
      request = request.or(
        'name.ilike.%$safeQuery%,address.ilike.%$safeQuery%,district.ilike.%$safeQuery%',
      );
    if (type != null) request = request.eq('property_type', type);
    final rows = await request.order('created_at', ascending: false).limit(50);
    final result = <Property>[];
    for (final row in rows) {
      var roomQuery = client
          .from('public_rooms')
          .select('id,price_monthly,facilities')
          .eq('property_id', row['id'])
          .eq('status', 'kosong');
      if (maxPrice != null)
        roomQuery = roomQuery.lte('price_monthly', maxPrice);
      final rooms = await roomQuery.order('price_monthly').limit(1);
      if (rooms.isEmpty) continue;
      result.add(
        Property.fromJson({
          ...row,
          ...rooms.first,
          'room_id': rooms.first['id'],
        }),
      );
    }
    return result;
  }

  @override
  Future<void> toggleFavorite(String propertyId) async {
    final userId = client.auth.currentUser!.id;
    final existing = await client
        .from('favorites')
        .select('property_id')
        .eq('user_id', userId)
        .eq('property_id', propertyId)
        .maybeSingle();
    if (existing == null) {
      await client.from('favorites').insert({
        'user_id': userId,
        'property_id': propertyId,
      });
    } else {
      await client
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('property_id', propertyId);
    }
  }
}

PropertyRepository makePropertyRepository() => AppConfig.useMockData
    ? DemoPropertyRepository()
    : SupabasePropertyRepository.create();
