import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/property.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../core/widgets/login_gate_sheet.dart';

class PropertyDetailScreen extends StatelessWidget {
  const PropertyDetailScreen({super.key, required this.property});
  final Property property;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Detail kos'),
          actions: [
            IconButton(
              onPressed: () async {
                if (!context.read<AuthProvider>().isAuthenticated) {
                  _gate(
                    context,
                    'menyimpan kos sebagai favorit',
                    action: 'favorite:${property.id}',
                  );
                  return;
                }
                await context.read<PropertyRepository>().toggleFavorite(
                      property.id,
                    );
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Favorit diperbarui.')),
                  );
              },
              icon: const Icon(Icons.favorite_border),
            ),
            IconButton(
              onPressed: () {
                if (context.read<AuthProvider>().isAuthenticated) {
                  context.push('/chat/${property.id}');
                } else {
                  _gate(
                    context,
                    'menghubungi pemilik kos',
                    action: 'chat:${property.id}',
                  );
                }
              },
              icon: const Icon(Icons.chat_bubble_outline),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              height: 190,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child:
                  const Center(child: Icon(Icons.home_work_outlined, size: 72)),
            ),
            const SizedBox(height: 18),
            Text(property.name,
                style: Theme.of(context).textTheme.headlineSmall),
            Text('${property.address}, ${property.district}'),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.star, color: AppTheme.rating),
                Text(' ${property.rating} · Rating penghuni'),
                const Spacer(),
                Text(property.type.toUpperCase()),
              ],
            ),
            const SizedBox(height: 18),
            Text('Tentang kos', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(property.description),
            const SizedBox(height: 18),
            Text('Fasilitas', style: Theme.of(context).textTheme.titleLarge),
            Wrap(
              spacing: 8,
              children:
                  property.facilities.map((f) => Chip(label: Text(f))).toList(),
            ),
            const SizedBox(height: 18),
            Text('Lokasi', style: Theme.of(context).textTheme.titleLarge),
            const ListTile(
              leading: Icon(Icons.location_on_outlined),
              title: Text('Kota Padang, Sumatera Barat'),
              subtitle: Text(
                'Peta dan jarak akan ditampilkan saat kunci Google Maps diatur.',
              ),
            ),
            const SizedBox(height: 18),
            Text('Kamar tersedia',
                style: Theme.of(context).textTheme.titleLarge),
            Card(
              child: ListTile(
                title: const Text('Kamar standar'),
                subtitle: Text('Fasilitas: ${property.facilities.join(', ')}'),
                trailing: Text('Rp ${property.monthlyPrice}/bln'),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                if (context.read<AuthProvider>().isAuthenticated) {
                  context.push('/booking/${property.id}', extra: property);
                } else {
                  _gate(context, 'booking:${property.id}');
                }
              },
              icon: const Icon(Icons.calendar_month),
              label: const Text('Booking kamar'),
            ),
            OutlinedButton.icon(
              onPressed: () {
                if (context.read<AuthProvider>().isAuthenticated) {
                  context.push('/survey/${property.id}', extra: property);
                } else {
                  _gate(
                    context,
                    'menjadwalkan survei kos ${property.name}',
                    action: 'survey:${property.id}',
                  );
                }
              },
              icon: const Icon(Icons.event_available),
              label: const Text('Jadwalkan survei'),
            ),
          ],
        ),
      );
  void _gate(BuildContext context, String label, {String? action}) {
    context.read<AuthProvider>().rememberAction(action ?? label);
    LoginGateSheet.show<void>(
      context,
      description: 'Masuk atau daftar untuk $label.',
      onLogin: () {
        Navigator.of(context).pop();
        context.go('/masuk');
      },
      onRegister: () {
        Navigator.of(context).pop();
        context.go('/daftar');
      },
      onLater: () => Navigator.of(context).pop(),
    );
  }
}
