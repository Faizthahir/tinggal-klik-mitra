import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

abstract interface class ChatRepository {
  Future<String> conversationFor(String bookingId);
  Future<List<Map<String, dynamic>>> listOwnerConversations();
  Stream<List<Map<String, dynamic>>> messages(String bookingId);
  Future<void> send(String bookingId, String body);
}

class DemoChatRepository implements ChatRepository {
  final Map<String, List<Map<String, dynamic>>> _cache = {};

  @override
  Future<String> conversationFor(String bookingId) async => bookingId;

  @override
  Future<List<Map<String, dynamic>>> listOwnerConversations() async => [];

  @override
  Stream<List<Map<String, dynamic>>> messages(String id) =>
      Stream.value(_cache[id] ?? []);

  @override
  Future<void> send(String id, String body) async {
    _cache.putIfAbsent(id, () => []).add({
      'id': DateTime.now().microsecondsSinceEpoch,
      'body': body,
      'sender_id': 'demo-user',
      'sender_name': 'Mitra Demo',
      'sent_at': DateTime.now().toIso8601String(),
    });
  }
}

class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository(this.client);
  final SupabaseClient client;

  factory SupabaseChatRepository.create() =>
      SupabaseChatRepository(Supabase.instance.client);

  @override
  Future<String> conversationFor(String bookingId) async => bookingId;

  @override
  Future<List<Map<String, dynamic>>> listOwnerConversations() async {
    final userId = client.auth.currentUser!.id;
    final listings = await client
        .from('kos_listings')
        .select('id,name')
        .eq('owner_id', userId);
    if (listings.isEmpty) return [];
    final names = {
      for (final listing in listings)
        listing['id'] as String: listing['name'] as String,
    };
    final bookings = await client
        .from('bookings')
        .select('id,listing_id,customer_name,move_in,status,kind,created_at')
        .inFilter('listing_id', names.keys.toList())
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(bookings.map((booking) => {
          ...booking,
          'listing_name': names[booking['listing_id']],
        }));
  }

  @override
  Stream<List<Map<String, dynamic>>> messages(String bookingId) => client
      .from('chat_messages')
      .stream(primaryKey: ['id'])
      .eq('booking_id', bookingId)
      .order('sent_at');

  @override
  Future<void> send(String bookingId, String body) async {
    final user = client.auth.currentUser!;
    final profile = await client
        .from('profiles')
        .select('display_name')
        .eq('id', user.id)
        .single();
    await client.from('chat_messages').insert({
      'booking_id': bookingId,
      'sender_id': user.id,
      'sender_name': profile['display_name'] ?? 'Mitra',
      'body': body.trim(),
    });
  }
}

ChatRepository makeChatRepository() => AppConfig.useMockData
    ? DemoChatRepository()
    : SupabaseChatRepository.create();
