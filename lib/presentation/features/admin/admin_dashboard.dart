import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/repositories/admin_repository.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late Future<Map<String, int>> _totals;
  @override
  void initState() {
    super.initState();
    _totals = context.read<AdminRepository>().totals();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dashboard Admin')),
    body: RefreshIndicator(
      onRefresh: () async =>
          setState(() => _totals = context.read<AdminRepository>().totals()),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Ringkasan platform',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, int>>(
            future: _totals,
            builder: (context, s) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: (s.data ?? {}).entries
                  .map(
                    (e) => SizedBox(
                      width: 150,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.value.toString(),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              Text(_label(e.key)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Antrean verifikasi pemilik',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: context.read<AdminRepository>().pendingVerifications(),
            builder: (context, s) => Column(
              children: (s.data ?? [])
                  .map(
                    (row) => Card(
                      child: ListTile(
                        title: Text('Pemilik ${row['owner_id']}'),
                        subtitle: const Text(
                          'Berkas tersimpan di bucket privat',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            final ownerId = row['owner_id'] as String;
                            if (v == 'view') {
                              _viewVerification(ownerId);
                            } else {
                              _verify(ownerId, v == 'approve');
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'view',
                              child: Text('Lihat berkas (tautan 2 menit)'),
                            ),
                            PopupMenuItem(
                              value: 'approve',
                              child: Text('Setujui'),
                            ),
                            PopupMenuItem(
                              value: 'reject',
                              child: Text('Tolak'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Moderasi listing',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: context.read<AdminRepository>().pendingProperties(),
            builder: (context, s) => Column(
              children: (s.data ?? [])
                  .map(
                    (row) => Card(
                      child: ListTile(
                        title: Text(row['name'] as String),
                        subtitle: Text(row['address'] as String),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) =>
                              _property(row['id'] as String, v == 'approve'),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'approve',
                              child: Text('Aktifkan'),
                            ),
                            PopupMenuItem(
                              value: 'reject',
                              child: Text('Tolak'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 18),
          const Card(
            child: ListTile(
              leading: Icon(Icons.payments_outlined),
              title: Text('Transaksi dan komisi'),
              subtitle: Text(
                'Laporan rinci tersedia melalui tabel transaksi dan laporan tahap selanjutnya.',
              ),
            ),
          ),
        ],
      ),
    ),
  );
  String _label(String key) => switch (key) {
    'profiles' => 'Pengguna',
    'properties' => 'Listing',
    'bookings' => 'Booking',
    'payments' => 'Transaksi',
    _ => key,
  };
  Future<void> _verify(String id, bool approve) async {
    final reason = approve ? null : 'Dokumen belum memenuhi persyaratan.';
    await context.read<AdminRepository>().reviewVerification(
      id,
      approve,
      reason,
    );
    if (mounted)
      setState(() => _totals = context.read<AdminRepository>().totals());
  }

  Future<void> _viewVerification(String ownerId) async {
    try {
      final urls = await context.read<AdminRepository>().verificationUrls(
        ownerId,
      );
      for (final url in urls) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Berkas verifikasi gagal dibuka: $error')),
        );
    }
  }

  Future<void> _property(String id, bool approve) async {
    await context.read<AdminRepository>().reviewProperty(
      id,
      approve,
      approve ? null : 'Listing perlu perbaikan.',
    );
    if (mounted)
      setState(() => _totals = context.read<AdminRepository>().totals());
  }
}
