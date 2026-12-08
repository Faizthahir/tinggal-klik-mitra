import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/repositories/owner_repository.dart';

class OwnerVerificationScreen extends StatefulWidget {
  const OwnerVerificationScreen({super.key});

  @override
  State<OwnerVerificationScreen> createState() =>
      _OwnerVerificationScreenState();
}

class _OwnerVerificationScreenState extends State<OwnerVerificationScreen> {
  late Future<_OwnerVerificationStatus> _verification;
  final _legalName = TextEditingController();
  final _phone = TextEditingController();
  final _bankName = TextEditingController();
  final _accountHolder = TextEditingController();
  final _accountNumber = TextEditingController();
  XFile? _identityPhoto;
  XFile? _selfiePhoto;
  final _picker = ImagePicker();
  var _submitting = false;
  var _submitted = false;
  var _canEdit = false;
  var _formInitialized = false;

  @override
  void initState() {
    super.initState();
    _verification = _loadStatus();
  }

  Future<_OwnerVerificationStatus> _loadStatus() async {
    final repository = context.read<OwnerRepository>();
    final verified = await repository.ownerVerified();
    final record = await repository.ownerVerificationRecord();
    final paymentAccount = await repository.paymentAccount();
    if (!_formInitialized) {
      _legalName.text = record?['legal_name']?.toString() ?? '';
      _phone.text = record?['phone']?.toString() ?? '';
      _bankName.text = _firstValue(
          record?['bank_name'], paymentAccount?['bank_name']?.toString() ?? '');
      _accountHolder.text = _firstValue(record?['account_holder'],
          paymentAccount?['account_name']?.toString() ?? '');
      _accountNumber.text = _firstValue(record?['account_number'],
          paymentAccount?['account_number']?.toString() ?? '');
      _formInitialized = true;
    }
    final status = record?['status']?.toString();
    _canEdit = status == 'draft' || status == 'rejected';
    _submitted = _isSubmittedStatus(record?['status']);
    // The verification FutureBuilder only rebuilds the status/document
    // section. The personal and bank fields live outside that subtree, so
    // rebuild the screen after the loaded status enables editing.
    if (mounted) setState(() {});
    return _OwnerVerificationStatus(verified: verified, record: record);
  }

  String _firstValue(Object? current, String fallback) {
    final value = current?.toString().trim() ?? '';
    return value.isNotEmpty ? value : fallback;
  }

  @override
  void dispose() {
    _legalName.dispose();
    _phone.dispose();
    _bankName.dispose();
    _accountHolder.dispose();
    _accountNumber.dispose();
    super.dispose();
  }

  Future<void> _pick(bool selfie) async {
    try {
      final photo = await _picker.pickImage(source: ImageSource.gallery);
      if (!mounted || photo == null) return;
      setState(() {
        if (selfie) {
          _selfiePhoto = photo;
        } else {
          _identityPhoto = photo;
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Foto tidak dapat dipilih: $error')),
      );
    }
  }

  Future<void> _submit() async {
    final repository = context.read<OwnerRepository>();
    if (!_canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Data hanya dapat diubah saat status draft atau ditolak.'),
        ),
      );
      return;
    }
    Map<String, dynamic>? record;
    try {
      record = (await _verification).record;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Data verifikasi gagal dimuat: $error')),
      );
      return;
    }
    if (!mounted) return;
    if (_legalName.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _bankName.text.trim().isEmpty ||
        _accountHolder.text.trim().isEmpty ||
        _accountNumber.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lengkapi data diri dan rekening.')),
      );
      return;
    }
    final hasKtp = _identityPhoto != null ||
        record?['ktp_object_path']?.toString().isNotEmpty == true;
    final hasSelfie = _selfiePhoto != null ||
        record?['selfie_object_path']?.toString().isNotEmpty == true;
    if (!hasKtp || !hasSelfie) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Pilih foto KTP dan selfie terlebih dahulu.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final ktpBytes = _identityPhoto == null
          ? null
          : await FlutterImageCompress.compressWithList(
              await _identityPhoto!.readAsBytes(),
              format: CompressFormat.jpeg,
              quality: 88,
            );
      final selfieBytes = _selfiePhoto == null
          ? null
          : await FlutterImageCompress.compressWithList(
              await _selfiePhoto!.readAsBytes(),
              format: CompressFormat.jpeg,
              quality: 88,
            );
      await repository.submitOwnerVerification(
        legalName: _legalName.text,
        phone: _phone.text,
        bankName: _bankName.text,
        accountHolder: _accountHolder.text,
        accountNumber: _accountNumber.text,
        ktpBytes: ktpBytes,
        selfieBytes: selfieBytes,
      );
      if (!mounted) return;
      setState(() {
        _submitted = true;
        _identityPhoto = null;
        _selfiePhoto = null;
        _verification = _loadStatus();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Data dan dokumen berhasil dikirim untuk ditinjau.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengajuan verifikasi gagal dikirim: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Verifikasi mitra')),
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
                  FutureBuilder<_OwnerVerificationStatus>(
                    future: _verification,
                    builder: (context, snapshot) {
                      final approved = snapshot.data?.verified == true;
                      final status = snapshot.data?.record?['status'];
                      final submitted =
                          _submitted || _isSubmittedStatus(status);
                      final rejected =
                          snapshot.data?.record?['status'] == 'rejected';
                      return Card(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          child: Row(
                            children: [
                              Icon(
                                approved
                                    ? Icons.verified_outlined
                                    : Icons.hourglass_top_outlined,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      approved
                                          ? 'Mitra terverifikasi'
                                          : rejected
                                              ? 'Dokumen perlu diperbaiki'
                                              : submitted
                                                  ? 'Sedang ditinjau admin'
                                                  : 'Dokumen belum dikirim',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.s4),
                                    Text(
                                      approved || submitted
                                          ? 'Biasanya selesai dalam 1 x 24 jam.'
                                          : _firstValue(
                                                  snapshot.data
                                                      ?.record?['review_note'],
                                                  snapshot
                                                          .data
                                                          ?.record?[
                                                              'rejection_reason']
                                                          ?.toString() ??
                                                      'Unggah KTP dan foto selfie untuk memulai.')
                                              .trim(),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              StatusChip(
                                label: approved
                                    ? 'Selesai'
                                    : rejected
                                        ? 'Ditolak'
                                        : submitted
                                            ? 'Diproses'
                                            : 'Belum dikirim',
                                variant: approved
                                    ? StatusVariant.success
                                    : rejected
                                        ? StatusVariant.error
                                        : StatusVariant.warning,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  Text('Data diri dan rekening',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _legalName,
                    enabled: _canEdit && !_submitting,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama sesuai identitas',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _phone,
                    enabled: _canEdit && !_submitting,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor telepon',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _bankName,
                    enabled: _canEdit && !_submitting,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Nama bank'),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _accountHolder,
                    enabled: _canEdit && !_submitting,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama pemilik rekening',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  TextField(
                    controller: _accountNumber,
                    enabled: _canEdit && !_submitting,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nomor rekening',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  Text('Tahapan verifikasi',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.s12),
                  FutureBuilder<_OwnerVerificationStatus>(
                    future: _verification,
                    builder: (context, snapshot) {
                      final approved = snapshot.data?.verified == true;
                      final status = snapshot.data?.record?['status'];
                      final submitted =
                          _submitted || _isSubmittedStatus(status);
                      final hasUnsentSelection =
                          _identityPhoto != null || _selfiePhoto != null;
                      final documentsSubmitted = !hasUnsentSelection &&
                          (submitted ||
                              status == 'approved' ||
                              status == 'rejected');
                      final dataComplete = _legalName.text.trim().isNotEmpty &&
                          _phone.text.trim().isNotEmpty &&
                          _bankName.text.trim().isNotEmpty &&
                          _accountHolder.text.trim().isNotEmpty &&
                          _accountNumber.text.trim().isNotEmpty;
                      return Column(
                        children: [
                          _step(context, '1', 'Data diri dan rekening',
                              dataComplete),
                          _step(context, '2', 'Unggah KTP dan foto selfie',
                              documentsSubmitted),
                          _step(
                            context,
                            '3',
                            'Tinjauan admin',
                            approved || status == 'rejected',
                            active: submitted,
                          ),
                          _step(context, '4', 'Akun aktif, kos bisa tayang',
                              approved),
                          const SizedBox(height: AppSpacing.s16),
                          _uploadCard(
                            context,
                            'KTP',
                            _identityPhoto,
                            () => _pick(false),
                            editable: _canEdit && !_submitting,
                            savedPath: snapshot.data?.record?['ktp_object_path']
                                ?.toString(),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          _uploadCard(
                            context,
                            'Foto selfie',
                            _selfiePhoto,
                            () => _pick(true),
                            editable: _canEdit && !_submitting,
                            savedPath: snapshot
                                .data?.record?['selfie_object_path']
                                ?.toString(),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.s16),
                      child: Text(
                        'Profil kos yang dibuat tetap tersimpan dan baru dapat ditayangkan setelah verifikasi disetujui.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  FilledButton(
                    onPressed: _submitting || !_canEdit ? null : _submit,
                    child: Text(
                      _submitting
                          ? 'Mengirim data dan dokumen…'
                          : 'Kirim untuk ditinjau',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  OutlinedButton.icon(
                    onPressed: () => _showVerificationHelp(context),
                    icon: const Icon(Icons.help_outline),
                    label: const Text('Panduan verifikasi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  bool _isSubmittedStatus(Object? status) =>
      status == 'submitted' || status == 'pending';

  Widget _step(BuildContext context, String number, String title, bool done,
          {bool active = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: done
                  ? AppColors.successBg
                  : active
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
              foregroundColor: done
                  ? AppColors.success
                  : Theme.of(context).colorScheme.onSurface,
              child: Text(done ? '✓' : number),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: Text(title)),
            if (done)
              const StatusChip(label: 'Selesai', variant: StatusVariant.success)
            else if (active)
              const StatusChip(
                  label: 'Diproses', variant: StatusVariant.warning),
            if (!done && !active)
              Text('Menunggu',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      )),
          ],
        ),
      );

  Widget _uploadCard(
          BuildContext context, String title, XFile? file, VoidCallback onTap,
          {required bool editable, required String? savedPath}) =>
      Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: editable ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              children: [
                if (file == null)
                  const Icon(Icons.upload_file_outlined,
                      color: AppColors.primary)
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(file.path),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        file != null
                            ? 'Dipilih · belum dikirim'
                            : savedPath?.isNotEmpty == true
                                ? editable
                                    ? 'Tersimpan · ketuk untuk mengganti'
                                    : 'Terkirim · menunggu tinjauan'
                                : 'Pilih gambar dari galeri',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );

  void _showVerificationHelp(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Pengajuan dikirim ke admin untuk ditinjau. Jika ditolak, baca catatan admin lalu perbarui data atau dokumen di halaman ini.',
        ),
      ),
    );
  }
}

class _OwnerVerificationStatus {
  const _OwnerVerificationStatus(
      {required this.verified, required this.record});

  final bool verified;
  final Map<String, dynamic>? record;
}
