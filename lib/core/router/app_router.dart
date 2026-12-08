import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../domain/models/app_user.dart';
import '../../domain/providers/auth_provider.dart';
import '../../presentation/features/auth/auth_screen.dart';
import '../../presentation/features/owner/owner_bookings_screen.dart';
import '../../presentation/features/owner/owner_chat_screen.dart';
import '../../presentation/features/owner/owner_dashboard_screen.dart';
import '../../presentation/features/owner/owner_finance_screen.dart';
import '../../presentation/features/owner/owner_invoice_detail_screen.dart';
import '../../presentation/features/owner/owner_invoices_screen.dart';
import '../../presentation/features/owner/owner_payment_confirmation_screen.dart';
import '../../presentation/features/owner/owner_payment_account_screen.dart';
import '../../presentation/features/owner/owner_main_shell.dart';
import '../../presentation/features/owner/owner_more_screen.dart';
import '../../presentation/features/owner/owner_notifications_screen.dart';
import '../../presentation/features/owner/owner_occupants_screen.dart';
import '../../presentation/features/owner/owner_rooms_screen.dart';
import '../../presentation/features/owner/owner_tools_screen.dart';
import '../../presentation/features/owner/owner_verification_screen.dart';
import '../../presentation/features/splash/splash_screen.dart';

GoRouter createRouter(AuthProvider auth) => GoRouter(
      initialLocation: '/splash',
      refreshListenable: auth,
      redirect: (context, state) {
        if (state.matchedLocation == '/splash') return null;
        if (!auth.sessionRestored) return null;

        final path = state.matchedLocation;
        final isAuthRoute = path == '/masuk' || path == '/daftar';

        if (path == '/') {
          return '/splash';
        }

        if (!auth.isAuthenticated) {
          return isAuthRoute ? null : '/masuk';
        }

        if (auth.user!.role != UserRole.owner) {
          return path == '/akses-ditolak' ? null : '/akses-ditolak';
        }

        if (isAuthRoute || path == '/akses-ditolak') return '/dashboard';
        if ({
          '/dashboard',
          '/pemilik/kamar',
          '/pemilik/tagihan',
          '/pemilik/profil-kos',
          '/pemilik/lainnya',
          '/pemilik/booking',
          '/pemilik/penghuni',
          '/pemilik/keuangan',
          '/pemilik/chat',
          '/pemilik/invoice-detail',
          '/pemilik/konfirmasi-pembayaran',
          '/pemilik/verifikasi',
          '/pemilik/rekening',
          '/pemilik/notifikasi',
        }.contains(path)) {
          return null;
        }
        return '/dashboard';
      },
      routes: [
        GoRoute(
          path: '/splash',
          builder: (_, __) => const SplashScreen(),
        ),
        GoRoute(
          path: '/',
          builder: (_, __) =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
        ),
        GoRoute(
          path: '/masuk',
          builder: (_, __) => const AuthScreen(register: false),
        ),
        GoRoute(
          path: '/daftar',
          builder: (_, __) => const AuthScreen(register: true),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerDashboardScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/kamar',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerRoomsScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/tagihan',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerInvoicesScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/profil-kos',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerToolsScreen(profileOnly: true),
          ),
        ),
        GoRoute(
          path: '/pemilik/lainnya',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerMoreScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/booking',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerBookingsScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/penghuni',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerOccupantsScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/keuangan',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerFinanceScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/chat',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerChatScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/notifikasi',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerNotificationsScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/invoice-detail',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            OwnerInvoiceDetailScreen(
              invoice: state.extra as Map<String, dynamic>? ?? const {},
            ),
          ),
        ),
        GoRoute(
          path: '/pemilik/konfirmasi-pembayaran',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            OwnerPaymentConfirmationScreen(
              invoice: state.extra as Map<String, dynamic>? ?? const {},
            ),
          ),
        ),
        GoRoute(
          path: '/pemilik/verifikasi',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerVerificationScreen(),
          ),
        ),
        GoRoute(
          path: '/pemilik/rekening',
          builder: (_, state) => _ownerShell(
            state.matchedLocation,
            const OwnerPaymentAccountScreen(),
          ),
        ),
        GoRoute(
          path: '/akses-ditolak',
          builder: (_, __) => const PartnerAccessDeniedScreen(),
        ),
      ],
    );

Widget _ownerShell(String location, Widget child) =>
    OwnerMainShell(location: location, child: child);

class PartnerAccessDeniedScreen extends StatelessWidget {
  const PartnerAccessDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Akses mitra')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Aplikasi ini khusus untuk akun pemilik kos/mitra. '
                  'Silakan masuk dengan akun mitra.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    await context.read<AuthProvider>().signOut();
                    if (context.mounted) context.go('/masuk');
                  },
                  child: const Text('Keluar dan kembali ke login'),
                ),
              ],
            ),
          ),
        ),
      );
}
