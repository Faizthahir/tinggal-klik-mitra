import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/owner_repository.dart';

class OwnerPaymentAccountScreen extends StatefulWidget {
  const OwnerPaymentAccountScreen({super.key});

  @override
  State<OwnerPaymentAccountScreen> createState() =>
      _OwnerPaymentAccountScreenState();
}

class _OwnerPaymentAccountScreenState extends State<OwnerPaymentAccountScreen> {
  final _bankName = TextEditingController();
  final _bankHolder = TextEditingController();
  final _bankNumber = TextEditingController();
  final _walletProvider = TextEditingController();
  final _walletHolder = TextEditingController();
  final _walletNumber = TextEditingController();
  final _picker = ImagePicker();
  late Future<Map<String, dynamic>?> _methods;
  late Future<List<Map<String, dynamic>>> _pending;
  Uint8List? _selectedQr;
  String? _qrisPath;
  final Map<String, Future<String>> _proofUrls = {};
  bool _initialized = false;
  bool _saving = false;
  String? _loadingProofFor;
  static final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  OwnerRepository get _repository => context.read<OwnerRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _methods = _repository.paymentAccount();
    _pending = _repository.pendingOwnerPaymentSubmissions();
    _proofUrls.clear();
    _initialized = false;
  }

  @override
  void dispose() {
    _bankName.dispose();
    _bankHolder.dispose();
    _bankNumber.dispose();
    _walletProvider.dispose();
    _walletHolder.dispose();
    _walletNumber.dispose();
    super.dispose();
  }

  void _initialize(Map<String, dynamic>? row) {
    if (_initialized) return;
    _bankName.text = row?['bank_name']?.toString() ?? '';
    _bankHolder.text = row?['bank_account_holder']?.toString() ?? '';
    _bankNumber.text = row?['bank_account_number']?.toString() ?? '';
    _walletProvider.text = row?['wallet_provider']?.toString() ?? '';
    _walletHolder.text = row?['wallet_account_holder']?.toString() ?? '';
    _walletNumber.text = row?['wallet_account_number']?.toString() ?? '';
    _qrisPath = row?['qris_path']?.toString();
    _initialized = true;
  }

  Future<void> _pickQris() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (file == null || !mounted) return;
    setState(() => _selectedQr = null);
    try {
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _selectedQr = bytes);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gambar QRIS gagal dibaca: $error')),
        );
      }
    }
  }

  Future<void> _save() async {
    final hasBank = _bankName.text.trim().isNotEmpty ||
        _bankHolder.text.trim().isNotEmpty ||
        _bankNumber.text.trim().isNotEmpty;
    final hasWallet = _walletProvider.text.trim().isNotEmpty ||
        _walletHolder.text.trim().isNotEmpty ||
        _walletNumber.text.trim().isNotEmpty;
    if (hasBank &&
        (_bankName.text.trim().isEmpty ||
            _bankHolder.text.trim().isEmpty ||
            _bankNumber.text.trim().isEmpty)) {
      _message('Lengkapi semua data transfer bank, atau kosongkan bagiannya.');
      return;
    }
    if (hasWallet &&
        (_walletProvider.text.trim().isEmpty ||
            _walletHolder.text.trim().isEmpty ||
            _walletNumber.text.trim().isEmpty)) {
      _message('Lengkapi semua data e-wallet, atau kosongkan bagiannya.');
      return;
    }
    if (!hasBank && !hasWallet && _qrisPath == null && _selectedQr == null) {
      _message('Simpan setidaknya satu metode pembayaran.');
      return;
    }

    setState(() => _saving = true);
    try {
      await _repository.saveOwnerPaymentMethods(
        bankName: _bankName.text,
        bankAccountHolder: _bankHolder.text,
        bankAccountNumber: _bankNumber.text,
        walletProvider: _walletProvider.text,
        walletAccountHolder: _walletHolder.text,
        walletAccountNumber: _walletNumber.text,
        qrisBytes: _selectedQr,
      );
      if (!mounted) return;
      setState(() {
        _selectedQr = null;
        _load();
      });
      _message('Metode pembayaran berhasil disimpan.');
    } catch (error) {
      _message('Metode pembayaran gagal disimpan: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _review(
    Map<String, dynamic> submission, {
    required bool approve,
  }) async {
    String? note;
    if (!approve) {
      final controller = TextEditingController();
      note = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Tolak bukti pembayaran'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan singkat',
              hintText: 'Contoh: nominal tidak sesuai',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialog, value);
              },
              child: const Text('Tolak bukti'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (note == null) return;
    }

    setState(() => _loadingProofFor = submission['id']?.toString());
    try {
      await _repository.reviewPaymentSubmission(
        id: submission['id'].toString(),
        approve: approve,
        reason: note,
      );
      if (!mounted) return;
      setState(() => _pending = _repository.pendingOwnerPaymentSubmissions());
      _message(approve
          ? 'Pembayaran disetujui dan tagihan ditandai lunas.'
          : 'Bukti ditolak. Pengguna dapat mengirim ulang.');
    } catch (error) {
      _message('Bukti gagal ditinjau: $error');
    } finally {
      if (mounted) setState(() => _loadingProofFor = null);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  Future<String> _proofUrl(String path) =>
      _proofUrls.putIfAbsent(path, () => _repository.paymentProofUrl(path));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Metode pembayaran & bukti')),
        body: RefreshIndicator(
          onRefresh: () async => setState(_load),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s16,
              AppSpacing.s20,
              AppSpacing.s32,
            ),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(AppSpacing.s16),
                  child: Text(
                    'Aktifkan satu atau beberapa tujuan pembayaran. Bukti akan tetap menunggu sampai kamu mencocokkannya dengan uang yang benar-benar masuk.',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s20),
              Text('Tujuan pembayaran',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s12),
              FutureBuilder<Map<String, dynamic>?>(
                future: _methods,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator();
                  }
                  if (snapshot.hasError) {
                    return _errorCard('Metode pembayaran gagal dimuat',
                        snapshot.error.toString());
                  }
                  _initialize(snapshot.data);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _methodCard(
                        title: 'QRIS statis',
                        subtitle:
                            'Pengguna memasukkan nominal tagihan secara manual.',
                        icon: Icons.qr_code_2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_selectedQr != null)
                              _qrPreview(
                                  Image.memory(_selectedQr!, height: 180))
                            else if (_qrisPath != null)
                              FutureBuilder<String>(
                                future: _repository.paymentProofUrl(_qrisPath!),
                                builder: (context, image) => image.hasError
                                    ? Text('QRIS gagal dimuat: ${image.error}')
                                    : image.hasData
                                        ? _qrPreview(Image.network(
                                            image.data!,
                                            height: 180,
                                            errorBuilder: (_, __, ___) =>
                                                const Text(
                                                    'QRIS gagal dimuat.'),
                                          ))
                                        : const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: Center(
                                                child:
                                                    CircularProgressIndicator()),
                                          ),
                              )
                            else
                              const Text('Belum ada gambar QRIS tersimpan.'),
                            const SizedBox(height: AppSpacing.s8),
                            OutlinedButton.icon(
                              onPressed: _saving ? null : _pickQris,
                              icon: const Icon(Icons.upload_file_outlined),
                              label: const Text('Pilih gambar QRIS'),
                            ),
                          ],
                        ),
                      ),
                      _methodCard(
                        title: 'Transfer bank',
                        subtitle: 'Data harus lengkap agar ditampilkan.',
                        icon: Icons.account_balance_outlined,
                        child: Column(children: [
                          _textField(_bankName, 'Nama bank'),
                          const SizedBox(height: AppSpacing.s8),
                          _textField(_bankHolder, 'Nama pemilik rekening'),
                          const SizedBox(height: AppSpacing.s8),
                          _textField(_bankNumber, 'Nomor rekening',
                              keyboard: TextInputType.number),
                        ]),
                      ),
                      _methodCard(
                        title: 'E-wallet',
                        subtitle: 'DANA, OVO, GoPay, atau penyedia lain.',
                        icon: Icons.account_balance_wallet_outlined,
                        child: Column(children: [
                          _textField(_walletProvider, 'Penyedia e-wallet'),
                          const SizedBox(height: AppSpacing.s8),
                          _textField(_walletHolder, 'Nama pemilik akun'),
                          const SizedBox(height: AppSpacing.s8),
                          _textField(_walletNumber, 'Nomor akun/telepon',
                              keyboard: TextInputType.phone),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Menyimpan…' : 'Simpan metode'),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.s24),
              Row(
                children: [
                  Expanded(
                    child: Text('Bukti menunggu tinjauan',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang bukti',
                    onPressed: () => setState(() => _pending =
                        _repository.pendingOwnerPaymentSubmissions()),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _pending,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.s20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return _errorCard(
                      'Daftar bukti gagal dimuat',
                      '${snapshot.error}\nPastikan SQL 018 sudah dijalankan.',
                    );
                  }
                  final rows = snapshot.data ?? [];
                  if (rows.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.s20),
                        child:
                            Text('Belum ada bukti pembayaran yang menunggu.'),
                      ),
                    );
                  }
                  return Column(
                    children: rows.map(_submissionCard).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      );

  Widget _methodCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) =>
      Card(
        margin: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleMedium)),
              ]),
              const SizedBox(height: AppSpacing.s4),
              Text(subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      )),
              const SizedBox(height: AppSpacing.s12),
              child,
            ],
          ),
        ),
      );

  Widget _textField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
  }) =>
      TextField(
        controller: controller,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
      );

  Widget _qrPreview(Widget image) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.s8),
          child: image,
        ),
      );

  Widget _submissionCard(Map<String, dynamic> row) {
    final id = row['id']?.toString() ?? '';
    final path = row['proof_object_path']?.toString() ?? '';
    final amount = (row['amount'] as num?)?.toInt() ?? 0;
    final time = DateTime.tryParse(row['submitted_at']?.toString() ?? '');
    final method = switch (row['payment_method']?.toString()) {
      'qris' => 'QRIS',
      'e_wallet' => 'E-wallet',
      _ => 'Transfer bank',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${row['listing_name'] ?? 'Kos'} · ${row['customer_name'] ?? 'Penghuni'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              '$method · ${_currency.format(amount)}${time == null ? '' : ' · ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(time.toLocal())}'}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.s12),
            if (path.isNotEmpty)
              FutureBuilder<String>(
                future: _proofUrl(path),
                builder: (context, image) {
                  if (image.hasError) {
                    return Container(
                      constraints: const BoxConstraints(minHeight: 120),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(AppSpacing.s12),
                      child: Text(
                        'Gambar bukti tidak dapat dimuat. Periksa bucket privat dan policy Storage.\n${image.error}',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  if (!image.hasData) {
                    return const SizedBox(
                      height: 190,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      image.data!,
                      height: 220,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 120,
                        child: Center(
                          child: Text(
                            'URL bukti tersedia, tetapi file gagal diunduh. Periksa bucket dan path Storage.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: AppSpacing.s12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loadingProofFor == id
                      ? null
                      : () => _review(row, approve: false),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: FilledButton(
                  onPressed: _loadingProofFor == id
                      ? null
                      : () => _review(row, approve: true),
                  child: const Text('Setujui'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(String title, String message) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s8),
              Text(message),
            ],
          ),
        ),
      );
}
