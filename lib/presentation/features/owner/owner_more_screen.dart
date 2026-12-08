import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_mode.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerMoreScreen extends StatefulWidget {
  const OwnerMoreScreen({super.key});

  @override
  State<OwnerMoreScreen> createState() => _OwnerMoreScreenState();
}

class _OwnerMoreScreenState extends State<OwnerMoreScreen> {
  late Future<List<Map<String, dynamic>>> _properties;
  late Future<bool> _verification;

  @override
  void initState() {
    super.initState();
    _properties = context.read<OwnerRepository>().listOwnerProperties();
    _verification = context.read<OwnerRepository>().ownerVerified();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final propertySelection = context.watch<OwnerPropertySelection>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s16,
                AppSpacing.s20,
                AppSpacing.s24,
              ),
              children: [
                Text(
                  'Lainnya',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _properties,
                  builder: (context, snapshot) {
                    final properties = snapshot.data ?? const [];
                    final property = properties
                            .where((row) =>
                                row['id']?.toString() ==
                                propertySelection.propertyId)
                            .firstOrNull ??
                        properties.firstOrNull;
                    final count = property?['rooms_total'] ?? 0;
                    final address =
                        property?['address']?.toString() ?? 'Padang';
                    return Card(
                      margin: EdgeInsets.zero,
                      color: Theme.of(context).colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Theme.of(context).dividerColor),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              child: Text(
                                _initials(
                                    property?['name']?.toString() ?? 'Kos'),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    property?['name']?.toString() ??
                                        user?.fullName ??
                                        'Profil kos belum dibuat',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Text(
                                    '$count kamar · $address',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            FutureBuilder<bool>(
                              future: _verification,
                              builder: (context, status) => _StatusTag(
                                label: status.data == true
                                    ? 'Terverifikasi'
                                    : 'Diproses',
                                verified: status.data == true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(children: [
                    _entry(
                      context,
                      Icons.account_balance_wallet_outlined,
                      'Laporan keuangan',
                      'Pendapatan dan tunggakan',
                      () => context.push('/pemilik/keuangan'),
                    ),
                    _entryDivider(context),
                    _entry(
                      context,
                      Icons.chat_bubble_outline,
                      'Pesan penghuni',
                      'Chat dan pengumuman',
                      () => context.go('/pemilik/chat'),
                    ),
                    _entryDivider(context),
                    _entry(
                      context,
                      Icons.home_work_outlined,
                      'Profil kos',
                      'Foto, fasilitas, dan aturan',
                      () => context.push('/pemilik/profil-kos'),
                    ),
                    _entryDivider(context),
                    _entry(
                      context,
                      Icons.account_balance_outlined,
                      'Metode pembayaran & bukti',
                      'Atur QRIS, bank, e-wallet, dan tinjau bukti',
                      () => context.push('/pemilik/rekening'),
                    ),
                    _entryDivider(context),
                    _entry(
                      context,
                      Icons.verified_user_outlined,
                      'Verifikasi mitra',
                      'Status dan dokumen akun',
                      () => context.push('/pemilik/verifikasi'),
                    ),
                    _entryDivider(context),
                    _entry(
                      context,
                      Icons.help_outline,
                      'Bantuan',
                      'Hubungi admin',
                      () => _showNotConnected(
                        context,
                        'Bantuan mitra',
                        'Saluran bantuan akan ditambahkan pada tahap integrasi berikutnya.',
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpacing.s16),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  child: ValueListenableBuilder<ThemeMode>(
                    valueListenable: appThemeMode,
                    builder: (context, mode, _) => _themeModeRow(context, mode),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: Theme.of(context).colorScheme.error,
                    side: BorderSide(color: Theme.of(context).dividerColor),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entry(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                  size: 20, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          )),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ]),
        ),
      );

  Widget _entryDivider(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 68, right: 14),
        child: Divider(height: 1, color: Theme.of(context).dividerColor),
      );

  Widget _themeModeRow(BuildContext context, ThemeMode mode) {
    final isDark = mode == ThemeMode.dark;
    return InkWell(
      onTap: () async => setAppThemeMode(
        isDark ? ThemeMode.light : ThemeMode.dark,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mode gelap',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        )),
                const SizedBox(height: 2),
                Text(
                  'Sesuaikan tampilan aplikasi',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: isDark,
            onChanged: (enabled) async => setAppThemeMode(
              enabled ? ThemeMode.dark : ThemeMode.light,
            ),
          ),
        ]),
      ),
    );
  }

  void _showNotConnected(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    return words.take(2).map((word) => word.isEmpty ? '' : word[0]).join();
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Sesi mitra pada perangkat ini akan diakhiri.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Keluar')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<AuthProvider>().signOut();
      if (context.mounted) context.go('/masuk');
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal keluar: $error')),
        );
      }
    }
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label, required this.verified});
  final String label;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: verified
            ? isDark
                ? AppColors.darkSuccessBg
                : AppColors.successBg
            : isDark
                ? AppColors.darkWarningBg
                : AppColors.warningBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: verified
                    ? isDark
                        ? AppColors.darkSuccess
                        : AppColors.success
                    : isDark
                        ? AppColors.darkWarning
                        : AppColors.warning,
              ),
        ),
      ),
    );
  }
}
