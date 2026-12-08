import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../domain/models/app_user.dart';
import '../../../domain/providers/auth_provider.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.register});
  final bool register;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _name = TextEditingController();
  late final AuthProvider _authProvider;
  bool _waitingForOAuth = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _agreeToTerms = false;
  @override
  void initState() {
    super.initState();
    _authProvider = context.read<AuthProvider>()..addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    if (_waitingForOAuth && _authProvider.user != null && mounted) {
      _waitingForOAuth = false;
      _routeAuthenticatedUser(_authProvider);
    }
  }

  void _routeAuthenticatedUser(AuthProvider auth) {
    context.go(
      auth.user!.role == UserRole.owner ? '/dashboard' : '/akses-ditolak',
    );
  }

  @override
  void dispose() {
    _authProvider.removeListener(_onAuthChanged);
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final size = MediaQuery.sizeOf(context);
    final headerHeight = widget.register ? 128.0 : 220.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF16382F),
                AppColors.primary,
                Color(0xFF3D8A73),
              ],
              stops: [0, .7, 1],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableHeight = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : size.height;
              final actualHeaderHeight = availableHeight < headerHeight + 240
                  ? (availableHeight * .24).clamp(96.0, headerHeight)
                  : headerHeight;
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: availableHeight),
                  child: Column(
                    children: [
                      SizedBox(
                        height: actualHeaderHeight,
                        child: SafeArea(
                          bottom: false,
                          child: _buildBrandHeader(context),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          minHeight: availableHeight - actualHeaderHeight,
                        ),
                        color: AppColors.background,
                        child: SafeArea(
                          top: false,
                          child: Form(
                            key: _form,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.s24,
                                AppSpacing.s24,
                                AppSpacing.s24,
                                AppSpacing.s24,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    widget.register
                                        ? 'Buat akun mitra'
                                        : 'Masuk ke ruang kerja mitra',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Text(
                                    widget.register
                                        ? 'Daftar dulu, lalu lengkapi verifikasi agar kosmu bisa tayang.'
                                        : 'Kelola kamar, penghuni, dan tagihan kosmu.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: AppColors.textSecondary,
                                          height: 1.5,
                                        ),
                                  ),
                                  const SizedBox(height: AppSpacing.s24),
                                  if (widget.register) ...[
                                    _field(
                                      label: 'Nama lengkap',
                                      controller: _name,
                                      hint: 'Sesuai KTP',
                                      icon: Icons.person_outline,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      validator: (value) => value == null ||
                                              value.trim().length < 2
                                          ? 'Masukkan nama lengkap.'
                                          : null,
                                    ),
                                    const SizedBox(height: AppSpacing.s16),
                                  ],
                                  _field(
                                    label: 'Email',
                                    controller: _email,
                                    hint: 'nama@email.com',
                                    icon: Icons.mail_outline,
                                    keyboardType: TextInputType.emailAddress,
                                    textCapitalization: TextCapitalization.none,
                                    validator: (value) => value == null ||
                                            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                                .hasMatch(value.trim())
                                        ? 'Masukkan email yang valid.'
                                        : null,
                                  ),
                                  const SizedBox(height: AppSpacing.s16),
                                  _field(
                                    label: 'Kata sandi',
                                    controller: _password,
                                    hint: widget.register
                                        ? 'Minimal 8 karakter'
                                        : 'Masukkan kata sandi',
                                    icon: Icons.lock_outline,
                                    obscureText: !_showPassword,
                                    suffix: IconButton(
                                      tooltip: _showPassword
                                          ? 'Sembunyikan kata sandi'
                                          : 'Tampilkan kata sandi',
                                      onPressed: () => setState(
                                          () => _showPassword = !_showPassword),
                                      icon: Icon(
                                        _showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                    validator: (value) => value == null ||
                                            value.length <
                                                (widget.register ? 8 : 6)
                                        ? 'Kata sandi minimal ${widget.register ? 8 : 6} karakter.'
                                        : null,
                                  ),
                                  if (widget.register) ...[
                                    const SizedBox(height: AppSpacing.s16),
                                    _field(
                                      label: 'Ulangi kata sandi',
                                      controller: _confirmPassword,
                                      hint: 'Ketik ulang kata sandi',
                                      icon: Icons.lock_outline,
                                      obscureText: !_showConfirmPassword,
                                      suffix: IconButton(
                                        tooltip: _showConfirmPassword
                                            ? 'Sembunyikan kata sandi'
                                            : 'Tampilkan kata sandi',
                                        onPressed: () => setState(() =>
                                            _showConfirmPassword =
                                                !_showConfirmPassword),
                                        icon: Icon(
                                          _showConfirmPassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                        ),
                                      ),
                                      validator: (value) =>
                                          value != _password.text
                                              ? 'Kata sandi belum sama.'
                                              : null,
                                    ),
                                    const SizedBox(height: AppSpacing.s12),
                                    _termsCheckbox(),
                                  ],
                                  if (auth.error != null) ...[
                                    const SizedBox(height: AppSpacing.s8),
                                    _errorMessage(auth.error!),
                                  ],
                                  const SizedBox(height: AppSpacing.s16),
                                  SizedBox(
                                    height: 52,
                                    child: FilledButton(
                                      onPressed: auth.loading ? null : _submit,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      child: auth.loading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              widget.register
                                                  ? 'Daftar'
                                                  : 'Masuk',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s16),
                                  _orDivider(),
                                  const SizedBox(height: AppSpacing.s16),
                                  SizedBox(
                                    height: 52,
                                    child: OutlinedButton(
                                      onPressed:
                                          auth.loading ? null : _googleLogin,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primary,
                                        backgroundColor: Colors.white,
                                        side: const BorderSide(
                                            color: AppColors.primary),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 24,
                                            height: 24,
                                            decoration: const BoxDecoration(
                                              color: AppColors.primaryContainer,
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: const Text(
                                              'G',
                                              style: TextStyle(
                                                color: AppColors.primaryDark,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.s8),
                                          Text(widget.register
                                              ? 'Daftar dengan Google'
                                              : 'Masuk dengan Google'),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (AppConfig.useMockData) ...[
                                    const SizedBox(height: AppSpacing.s12),
                                    const Text(
                                      'Mode demo aktif: akun hanya tersimpan di perangkat ini.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.s24),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        widget.register
                                            ? 'Sudah punya akun?'
                                            : 'Belum punya akun?',
                                        style: const TextStyle(
                                            color: AppColors.textSecondary),
                                      ),
                                      TextButton(
                                        onPressed: () => context.go(
                                            widget.register
                                                ? '/masuk'
                                                : '/daftar'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.primary,
                                          minimumSize: const Size(44, 44),
                                        ),
                                        child: Text(
                                          widget.register ? 'Masuk' : 'Daftar',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader(BuildContext context) {
    if (widget.register) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Kembali ke masuk',
              onPressed: () => context.go('/masuk'),
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: .16),
                fixedSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            ),
            const SizedBox(width: AppSpacing.s8),
            _brandMark(52),
            const SizedBox(width: AppSpacing.s12),
            const _BrandName(fontSize: 20),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s24),
      child: Row(
        children: [
          _brandMark(84),
          const SizedBox(width: AppSpacing.s16),
          const _BrandName(fontSize: 28),
        ],
      ),
    );
  }

  Widget _brandMark(double size) => SvgPicture.string(
        _mitraLogoSvg,
        width: size,
        height: size,
        fit: BoxFit.contain,
        semanticsLabel: 'Logo Tinggal Klik Mitra',
      );

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool obscureText = false,
    Widget? suffix,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.s4, bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            textCapitalization: textCapitalization,
            obscureText: obscureText,
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, size: 20),
              suffixIcon: suffix,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s16, vertical: AppSpacing.s16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.4),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.error),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppColors.error, width: 1.4),
              ),
            ),
          ),
        ],
      );

  Widget _termsCheckbox() => InkWell(
        onTap: () => setState(() => _agreeToTerms = !_agreeToTerms),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: _agreeToTerms,
                  activeColor: AppColors.primary,
                  onChanged: (value) =>
                      setState(() => _agreeToTerms = value ?? false),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                      children: [
                        TextSpan(text: 'Saya setuju dengan '),
                        TextSpan(
                          text: 'Syarat dan Ketentuan',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(text: ' serta '),
                        TextSpan(
                          text: 'Kebijakan Privasi',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _orDivider() => Row(
        children: [
          const Expanded(child: Divider(color: AppColors.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
            child: Text(
              'atau',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const Expanded(child: Divider(color: AppColors.border)),
        ],
      );

  Widget _errorMessage(String message) => Container(
        padding: const EdgeInsets.all(AppSpacing.s12),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 20),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          ],
        ),
      );

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (widget.register && !_agreeToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Setujui syarat dan ketentuan untuk melanjutkan.'),
        ),
      );
      return;
    }
    final auth = context.read<AuthProvider>();
    final ok = widget.register
        ? await auth.signUp(_email.text, _password.text, _name.text)
        : await auth.signIn(_email.text, _password.text);
    if (!mounted) return;
    if (!ok) {
      final error = auth.error;
      if (widget.register &&
          error?.startsWith('Pendaftaran berhasil.') == true) {
        auth.clearError();
        final messenger = ScaffoldMessenger.of(context);
        context.go('/masuk');
        messenger.showSnackBar(
          SnackBar(content: Text(error!)),
        );
      }
      return;
    }
    _routeAuthenticatedUser(auth);
  }

  Future<void> _googleLogin() async {
    final auth = context.read<AuthProvider>();
    _waitingForOAuth = true;
    final ok = await auth.signInWithGoogle();
    if (!mounted) return;
    if (!ok) {
      _waitingForOAuth = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error ?? 'Google Sign-In gagal.')),
      );
      return;
    }
    if (auth.user != null && _waitingForOAuth) {
      _waitingForOAuth = false;
      _routeAuthenticatedUser(auth);
    }
  }
}

class _BrandName extends StatelessWidget {
  const _BrandName({required this.fontSize});

  final double fontSize;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tinggal Klik',
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -.4,
              height: 1.1,
            ),
          ),
          Text(
            'Mitra',
            style: TextStyle(
              color: const Color(0xFF7EE2B8),
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -.4,
              height: 1.1,
            ),
          ),
        ],
      );
}

const _mitraLogoSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
<defs>
  <linearGradient id="c" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#B6F5DC"/><stop offset="1" stop-color="#5FD3A4"/>
  </linearGradient>
</defs>
<g transform="translate(76 76) scale(.703)">
  <path d="M256 80 400 132V262C400 348 338 402 256 432 174 402 112 348 112 262V132Z" fill="#FFFFFF" stroke="#FFFFFF" stroke-width="16" stroke-linejoin="round"/>
  <path d="M256 168 350 250V340a14 14 0 0 1-14 14H176a14 14 0 0 1-14-14V250Z" fill="#2F6B5E" stroke="#2F6B5E" stroke-width="16" stroke-linejoin="round"/>
  <circle cx="230" cy="280" r="15" fill="#FFFFFF"/><path d="M222 290 217 334H243L238 290Z" fill="#FFFFFF"/>
  <path d="M276 288V394L304 369 322 410 346 399 327 361 364 357Z" fill="url(#c)" stroke="#1F4A41" stroke-width="12" stroke-linejoin="round"/>
</g>
</svg>
''';
