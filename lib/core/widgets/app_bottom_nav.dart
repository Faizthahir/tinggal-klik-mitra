import 'package:flutter/material.dart';

enum AppBottomNavType { guest, owner }

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.type,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final AppBottomNavType type;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _guestDestinations = <NavigationDestination>[
    NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home),
        label: 'Beranda'),
    NavigationDestination(
        icon: Icon(Icons.favorite_border),
        selectedIcon: Icon(Icons.favorite),
        label: 'Favorit'),
    NavigationDestination(
        icon: Icon(Icons.chat_bubble_outline),
        selectedIcon: Icon(Icons.chat_bubble),
        label: 'Pesan'),
    NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Profil'),
  ];
  static const _ownerDestinations = <NavigationDestination>[
    NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Dashboard'),
    NavigationDestination(
        icon: Icon(Icons.meeting_room_outlined),
        selectedIcon: Icon(Icons.meeting_room),
        label: 'Kamar'),
    NavigationDestination(
        icon: Icon(Icons.people_outline),
        selectedIcon: Icon(Icons.people),
        label: 'Penghuni'),
    NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long),
        label: 'Tagihan'),
    NavigationDestination(
        icon: Icon(Icons.menu),
        selectedIcon: Icon(Icons.menu_open),
        label: 'Lainnya'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          destinations: type == AppBottomNavType.guest
              ? _guestDestinations
              : _ownerDestinations,
        ),
      );
}
