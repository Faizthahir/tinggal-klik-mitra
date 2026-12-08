import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../domain/providers/auth_provider.dart';
import '../../../domain/models/app_user.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Akun')),
    body: context.watch<AuthProvider>().isAuthenticated
        ? _signedIn(context)
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 72),
                  const SizedBox(height: 16),
                  Text(
                    'Masuk untuk mengelola kos dan akun',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => context.go('/masuk'),
                    child: const Text('Masuk'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/masuk?daftar=1'),
                    child: const Text('Buat akun'),
                  ),
                ],
              ),
            ),
          ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: 3,
      onDestinationSelected: (index) {
        if (index != 3) context.go('/');
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          label: 'Beranda',
        ),
        NavigationDestination(icon: Icon(Icons.search), label: 'Cari'),
        NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Peta'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Akun'),
      ],
    ),
  );

  Widget _signedIn(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          user.fullName.isEmpty ? user.email : user.fullName,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(user.email),
        const SizedBox(height: 20),
        if (user.role == UserRole.user)
          Card(
            child: ListTile(
              leading: const Icon(Icons.home_work_outlined),
              title: const Text('Kos Saya'),
              subtitle: const Text('Sewa, tagihan, dan pembayaran'),
              onTap: () => context.push('/kos-saya'),
            ),
          ),
        if (user.role == UserRole.owner || user.role == UserRole.admin)
          Card(
            child: ListTile(
              leading: const Icon(Icons.dashboard_outlined),
              title: const Text('Dashboard'),
              onTap: () => context.go('/dashboard/${user.role.name}'),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Pengaturan'),
          ),
        ),
        TextButton.icon(
          onPressed: () async {
            await context.read<AuthProvider>().signOut();
            if (context.mounted) context.go('/');
          },
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
        ),
      ],
    );
  }
}
