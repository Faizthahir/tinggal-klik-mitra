import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_bottom_nav.dart';
import 'empty_state.dart';
import 'kos_card.dart';
import 'login_gate_sheet.dart';
import 'outline_button.dart';
import 'primary_button.dart';
import 'room_tile.dart';
import 'section_header.dart';
import 'status_chip.dart';

class WidgetGalleryPage extends StatelessWidget {
  const WidgetGalleryPage({super.key});

  static const _longCopy =
      'Kost Putri Melati dekat kampus dengan akses gerbang utama, area parkir, dapur bersama, dan pengelola yang dapat dihubungi setiap hari.';
  static const _longTitle =
      'Informasi ketersediaan kamar dan fasilitas kos untuk calon penghuni';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Widget gallery')),
        bottomNavigationBar: AppBottomNav(
          type: AppBottomNavType.owner,
          selectedIndex: 0,
          onDestinationSelected: (_) {},
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.s20),
                children: [
                  Text(
                    'Fondasi komponen bersama',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Pratinjau normal, teks panjang, dan skala teks 1,3x.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  _section(context, 'Tombol', _buttonSamples()),
                  _section(context, 'Status', _statusSamples()),
                  _section(context, 'Kartu kos', _kosSamples()),
                  _section(context, 'Tile kamar', _roomSamples(context)),
                  _section(
                      context, 'Navigasi bawah', _navigationSamples(context)),
                  _section(context, 'Section header',
                      _sectionHeaderSamples(context)),
                  _section(context, 'Empty state', _emptyStateSamples()),
                  _section(context, 'Login gate sheet', _loginGateSample()),
                  _section(context, 'Font 1,3x', _scaledSamples(context)),
                  const SizedBox(height: AppSpacing.s24),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _section(BuildContext context, String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: title),
            const SizedBox(height: AppSpacing.s12),
            child,
          ],
        ),
      );

  Widget _buttonSamples() => const Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          PrimaryButton(label: 'Simpan'),
          OutlineButton(label: 'Lihat detail'),
          PrimaryButton(
              label: 'Lanjutkan tindakan yang dipilih',
              icon: Icons.arrow_forward),
        ],
      );

  Widget _statusSamples() => const Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          StatusChip(
              label: 'Lunas',
              variant: StatusVariant.success,
              icon: Icons.check_circle_outline),
          StatusChip(
              label: 'Belum bayar',
              variant: StatusVariant.warning,
              icon: Icons.schedule),
          StatusChip(
              label: 'Terlambat',
              variant: StatusVariant.error,
              icon: Icons.error_outline),
          StatusChip(
              label: 'Kamar kosong',
              variant: StatusVariant.info,
              icon: Icons.meeting_room_outlined),
        ],
      );

  Widget _kosSamples() => const Column(
        children: [
          KosCard(
              name: 'Kost Melati',
              address: 'Padang Barat, Kota Padang',
              price: 'Rp 1.200.000 / bulan',
              status: 'Terverifikasi'),
          SizedBox(height: AppSpacing.s12),
          KosCard(
              name: _longTitle,
              address: _longCopy,
              price: 'Rp 1.250.000 / bulan',
              status: 'Menunggu verifikasi'),
        ],
      );

  Widget _roomSamples(BuildContext context) => const Column(
        children: [
          RoomTile(label: 'Kamar A-01', state: RoomState.occupied),
          SizedBox(height: AppSpacing.s8),
          RoomTile(
              label: 'Kamar kosong nomor 12 dengan nama panjang',
              state: RoomState.empty),
        ],
      );

  Widget _navigationSamples(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Versi tamu', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s8),
          const _NavPreview(type: AppBottomNavType.guest),
          const SizedBox(height: AppSpacing.s12),
          Text('Versi pemilik', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s8),
          const _NavPreview(type: AppBottomNavType.owner),
        ],
      );

  Widget _sectionHeaderSamples(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
              title: 'Kos terdekat',
              subtitle: 'Pilihan di sekitar lokasi Anda',
              trailing: TextButton(
                  onPressed: () {}, child: const Text('Lihat semua'))),
          const SizedBox(height: AppSpacing.s16),
          const SectionHeader(title: _longTitle, subtitle: _longCopy),
        ],
      );

  Widget _emptyStateSamples() => const Column(
        children: [
          EmptyState(
              title: 'Belum ada pesan',
              message: 'Pesan dari pemilik kos akan terlihat di halaman ini.',
              icon: Icons.chat_bubble_outline),
          SizedBox(height: AppSpacing.s12),
          EmptyState(
              title: _longTitle,
              message: _longCopy,
              icon: Icons.search_off,
              action: OutlineButton(label: 'Ubah pencarian')),
        ],
      );

  Widget _loginGateSample() => DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child:
            LoginGateSheet(onLogin: () {}, onRegister: () {}, onLater: () {}),
      );

  Widget _scaledSamples(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: _longTitle, subtitle: _longCopy),
            SizedBox(height: AppSpacing.s12),
            KosCard(
                name: _longTitle,
                address: _longCopy,
                price: 'Rp 1.250.000 / bulan'),
            SizedBox(height: AppSpacing.s12),
            Wrap(spacing: AppSpacing.s8, runSpacing: AppSpacing.s8, children: [
              PrimaryButton(label: 'Lanjutkan tindakan yang dipilih'),
              OutlineButton(label: 'Periksa informasi lengkap'),
            ]),
          ],
        ),
      );
}

class _NavPreview extends StatelessWidget {
  const _NavPreview({required this.type});
  final AppBottomNavType type;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: AppColors.surface,
          child: AppBottomNav(
              type: type, selectedIndex: 0, onDestinationSelected: (_) {}),
        ),
      );
}
