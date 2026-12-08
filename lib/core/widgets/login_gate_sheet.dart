import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'outline_button.dart';
import 'primary_button.dart';

class LoginGateSheet extends StatelessWidget {
  const LoginGateSheet(
      {super.key,
      required this.onLogin,
      required this.onRegister,
      required this.onLater,
      this.description =
          'Simpan kos favorit dan lanjutkan aktivitas dengan akun Anda.'});

  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final VoidCallback onLater;
  final String description;

  static Future<T?> show<T>(
    BuildContext context, {
    required VoidCallback onLogin,
    required VoidCallback onRegister,
    required VoidCallback onLater,
    String? description,
  }) =>
      showModalBottomSheet<T>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: false,
        backgroundColor: AppColors.surface,
        barrierColor: AppColors.scrim,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => LoginGateSheet(
          onLogin: onLogin,
          onRegister: onRegister,
          onLater: onLater,
          description: description ??
              'Simpan kos favorit dan lanjutkan aktivitas dengan akun Anda.',
        ),
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20, AppSpacing.s8, AppSpacing.s20, AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_outline,
                      color: AppColors.onPrimaryContainer, size: 24),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Text('Masuk dulu untuk melanjutkan',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                  textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s8),
              Text(description,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s24),
              PrimaryButton(label: 'Masuk', onPressed: onLogin),
              const SizedBox(height: AppSpacing.s8),
              OutlineButton(label: 'Daftar akun baru', onPressed: onRegister),
              const SizedBox(height: AppSpacing.s4),
              TextButton(onPressed: onLater, child: const Text('Nanti saja')),
            ],
          ),
        ),
      );
}
