import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_bottom_nav.dart';

class OwnerMainShell extends StatelessWidget {
  const OwnerMainShell({
    super.key,
    required this.child,
    required this.location,
  });

  final Widget child;
  final String location;

  int get _selectedIndex {
    if (location == '/dashboard' ||
        location.startsWith('/pemilik/notifikasi')) {
      return 0;
    }
    if (location.startsWith('/pemilik/kamar')) return 1;
    if (location.startsWith('/pemilik/penghuni')) return 2;
    if (location.startsWith('/pemilik/tagihan') ||
        location.startsWith('/pemilik/invoice') ||
        location.startsWith('/pemilik/konfirmasi-pembayaran')) {
      return 3;
    }
    return 4;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: child,
        bottomNavigationBar: AppBottomNav(
          type: AppBottomNavType.owner,
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) => context.go(switch (index) {
            0 => '/dashboard',
            1 => '/pemilik/kamar',
            2 => '/pemilik/penghuni',
            3 => '/pemilik/tagihan',
            _ => '/pemilik/lainnya',
          }),
        ),
      );
}
