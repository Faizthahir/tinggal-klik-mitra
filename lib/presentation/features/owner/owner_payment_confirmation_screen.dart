import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/repositories/owner_repository.dart';

class OwnerPaymentConfirmationScreen extends StatefulWidget {
  const OwnerPaymentConfirmationScreen({super.key, required this.invoice});
  final Map<String, dynamic> invoice;

  @override
  State<OwnerPaymentConfirmationScreen> createState() =>
      _OwnerPaymentConfirmationScreenState();
}

class _OwnerPaymentConfirmationScreenState
    extends State<OwnerPaymentConfirmationScreen> {
  late Future<Map<String, dynamic>?> _submission;
  Future<String>? _proofUrl;
  String? _proofPath;
  bool _saving = false;

  OwnerRepository get _repository => context.read<OwnerRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _submission = _repository.paymentSubmissionForInvoice(
      widget.invoice['id']?.toString() ?? '',
    );
    _proofUrl = null;
    _proofPath = null;
  }

  Future<void> _review(
    Map<String, dynamic> submission, {
    required bool approve,
  }) async {
    String? reason;
    if (!approve) {
      final reasonController = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Tolak bukti pembayaran'),
          content: TextField(
            controller: reasonController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan penolakan',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialog, reasonController.text.trim()),
              child: const Text('Tolak bukti'),
            ),
          ],
        ),
      );
      reasonController.dispose();
      if (reason == null) return;
    }
    setState(() => _saving = true);
    try {
      await _repository.reviewPaymentSubmission(
        id: submission['id'] as String,
        approve: approve,
        reason: reason,
      );
      if (!mounted) return;
      if (approve) {
        final amount = (widget.invoice['amount'] as num?)?.toInt() ?? 0;
        final lateFee = (widget.invoice['late_fee'] as num?)?.toInt() ?? 0;
        context.go(
          '/pemilik/invoice-detail',
          extra: {
            ...widget.invoice,
            'status': 'paid',
            'paid_amount': amount + lateFee,
          },
        );
        return;
      }
      setState(_load);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bukti ditolak dan alasan disimpan.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pemeriksaan pembayaran gagal: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final invoiceAmount = (widget.invoice['amount'] as num?)?.toInt() ?? 0;
    final lateFee = (widget.invoice['late_fee'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Konfirmasi pembayaran')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: FutureBuilder<Map<String, dynamic>?>(
              future: _submission,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.s20),
                      child: Text(
                        'Bukti pembayaran gagal dimuat: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final submission = snapshot.data;
                final proofPath = submission?['proof_path']?.toString();
                if (proofPath != null && proofPath != _proofPath) {
                  _proofPath = proofPath;
                  _proofUrl = _repository.paymentProofUrl(proofPath);
                }
                final isPending = submission?['status'] == 'pending';
                final amount = (submission?['amount'] as num?)?.toInt() ??
                    invoiceAmount + lateFee;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s16,
                    AppSpacing.s20,
                    AppSpacing.s24,
                  ),
                  children: [
                    Text('Konfirmasi pembayaran',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.s12),
                    Card(
                      child: ListTile(
                        title: Text(
                            widget.invoice['customer_name']?.toString() ??
                                'Penghuni'),
                        subtitle: Text(
                          '${widget.invoice['listing_name'] ?? 'Kos'} · ${_invoiceNumber(widget.invoice)}',
                        ),
                        trailing: StatusChip(
                          label: submission == null
                              ? 'Belum ada bukti'
                              : _statusLabel(submission['status']?.toString()),
                          variant: submission == null
                              ? StatusVariant.info
                              : submission['status'] == 'approved'
                                  ? StatusVariant.success
                                  : submission['status'] == 'rejected'
                                      ? StatusVariant.error
                                      : StatusVariant.warning,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Text('Bukti transfer',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.s8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        child: Column(
                          children: [
                            _proofImage(context, submission),
                            const SizedBox(height: AppSpacing.s8),
                            TextButton.icon(
                              onPressed: _proofUrl == null
                                  ? null
                                  : () => _showProof(context),
                              icon: const Icon(Icons.zoom_in),
                              label: const Text('Perbesar gambar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        child: Column(
                          children: [
                            _row(
                                context,
                                'Metode',
                                submission?['method']?.toString() ??
                                    'Transfer bank'),
                            _row(
                              context,
                              'Diunggah',
                              _formatDate(submission?['submitted_at']),
                            ),
                            _row(context, 'Jumlah tagihan',
                                currency.format(invoiceAmount + lateFee)),
                            _row(context, 'Jumlah pembayaran',
                                currency.format(amount)),
                            if (submission?['rejection_reason'] != null)
                              _row(context, 'Alasan penolakan',
                                  submission!['rejection_reason'].toString()),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    FilledButton.icon(
                      onPressed: isPending && !_saving
                          ? () => _review(submission!, approve: true)
                          : null,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('Konfirmasi lunas'),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    OutlinedButton.icon(
                      onPressed: isPending && !_saving
                          ? () => _review(submission!, approve: false)
                          : null,
                      icon: const Icon(Icons.close),
                      label: const Text('Tolak bukti'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _proofImage(
    BuildContext context,
    Map<String, dynamic>? submission,
  ) {
    if (submission == null || _proofUrl == null) {
      return Container(
        constraints: const BoxConstraints(minHeight: 220),
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Text(
              submission == null
                  ? 'Belum ada bukti pembayaran untuk invoice ini.'
                  : 'Memuat bukti pembayaran…',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return FutureBuilder<String>(
      future: _proofUrl,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SizedBox(
            height: 220,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s12),
                child: Text(
                  'Gambar bukti gagal dimuat. Periksa bucket privat dan policy Storage.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 220,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            snapshot.data!,
            width: double.infinity,
            height: 280,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox(
              height: 220,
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
    );
  }

  void _showProof(BuildContext context) {
    final proof = _proofUrl;
    if (proof == null) return;
    showDialog<void>(
      context: context,
      builder: (dialog) => Dialog(
        child: FutureBuilder<String>(
          future: proof,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: Text('Bukti gagal dimuat: ${snapshot.error}'),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.s24),
                child: CircularProgressIndicator(),
              );
            }
            return InteractiveViewer(
              child: Image.network(
                snapshot.data!,
                errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(AppSpacing.s24),
                  child: Text('File bukti tidak dapat diunduh dari Storage.'),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s8),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      )),
            ),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
          ],
        ),
      );

  String _formatDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? '—'
        : DateFormat('d MMM yyyy, HH.mm', 'id_ID').format(date);
  }

  String _statusLabel(String? status) => switch (status) {
        'approved' => 'Lunas',
        'rejected' => 'Ditolak',
        _ => 'Perlu dicek',
      };

  String _invoiceNumber(Map<String, dynamic> row) {
    final id = row['id']?.toString() ?? '';
    return id.length > 8 ? 'INV-${id.substring(0, 8).toUpperCase()}' : id;
  }
}
