import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/document_service.dart';
import '../../../data/repositories/invoice_repository.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../domain/models/invoice.dart';

class MyRentScreen extends StatefulWidget {
  const MyRentScreen({super.key});
  @override
  State<MyRentScreen> createState() => _MyRentScreenState();
}

class _MyRentScreenState extends State<MyRentScreen> {
  late Future<List<Invoice>> _invoices;
  late Future<List<Map<String, dynamic>>> _bookings;

  @override
  void initState() {
    super.initState();
    _invoices = context.read<InvoiceRepository>().listMine();
    _bookings = context.read<BookingRepository>().listMyBookings();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kos Saya')),
        body: Column(
          children: [
            Expanded(flex: 2, child: _bookingSection()),
            const Divider(height: 1),
            Expanded(
              flex: 3,
              child: FutureBuilder<List<Invoice>>(
                future: _invoices,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Tagihan gagal dimuat: ${snapshot.error}'),
                    );
                  }
                  final rows = snapshot.data ?? [];
                  if (rows.isEmpty) {
                    return const Center(
                      child: Text('Belum ada sewa aktif atau tagihan.'),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => setState(
                      () => _invoices =
                          context.read<InvoiceRepository>().listMine(),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: rows.map(_invoiceCard).toList(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );

  Widget _bookingSection() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _bookings,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
                child: Text('Booking gagal dimuat: ${snapshot.error}'));
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('Belum ada booking.'));
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text('Booking', style: Theme.of(context).textTheme.titleLarge),
              ...rows.map(_bookingCard),
            ],
          );
        },
      );

  Widget _bookingCard(Map<String, dynamic> booking) => Card(
        child: ListTile(
          title: Text('Status: ${booking['status']}'),
          subtitle: Text('${booking['start_at']} sampai ${booking['end_at']}'),
          trailing: booking['status'] == 'dikonfirmasi' ||
                  booking['status'] == 'menunggu_pembayaran'
              ? TextButton(
                  onPressed: () => _payBooking(booking),
                  child: const Text('Bayar'),
                )
              : null,
        ),
      );

  Widget _invoiceCard(Invoice invoice) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tagihan ${invoice.period.substring(0, 10)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('Jatuh tempo ${invoice.dueAt.substring(0, 10)}'),
              Text('Status: ${invoice.status}'),
              Text(
                'Sisa ${_money(invoice.remaining)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => _transfer(invoice),
                    child: const Text('Bayar sekarang'),
                  ),
                  TextButton.icon(
                    onPressed: () => DocumentService.printInvoice(
                      invoice,
                      tenant: 'Penghuni',
                      property: 'Kos Anda',
                    ),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Invoice PDF'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  String _money(int amount) =>
      'Rp ${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

  Future<void> _payBooking(Map<String, dynamic> booking) async {
    try {
      final redirect = await context.read<PaymentRepository>().createPayment(
            bookingId: booking['id'] as String,
            amount: (booking['total_amount'] as num).toInt(),
          );
      if (AppConfig.useMockData) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(redirect)));
        }
        return;
      }
      if (!await launchUrl(
        Uri.parse(redirect),
        mode: LaunchMode.externalApplication,
      )) {
        throw Exception('Tautan pembayaran gagal dibuka.');
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pembayaran booking gagal: $error')),
        );
      }
    }
  }

  Future<void> _transfer(Invoice invoice) async {
    try {
      final repository = context.read<InvoiceRepository>();
      final methods = await repository.paymentMethods(invoice);
      if (!mounted) return;
      final available = <Map<String, String>>[];
      if ((methods['qris_path']?.toString() ?? '').isNotEmpty) {
        available.add({'id': 'qris', 'name': 'QRIS'});
      }
      if ([
        methods['bank_name'],
        methods['bank_account_holder'],
        methods['bank_account_number']
      ].every((value) => value != null && value.toString().trim().isNotEmpty)) {
        available.add({'id': 'bank_transfer', 'name': 'Transfer bank'});
      }
      if ([
        methods['wallet_provider'],
        methods['wallet_account_holder'],
        methods['wallet_account_number']
      ].every((value) => value != null && value.toString().trim().isNotEmpty)) {
        available.add({'id': 'e_wallet', 'name': 'E-wallet'});
      }
      if (available.isEmpty) {
        throw Exception(
            'Mitra belum mengatur tujuan pembayaran untuk kos ini.');
      }
      final qrUrl = methods['qris_path'] == null
          ? null
          : await repository.paymentQrUrl(methods['qris_path'].toString());
      if (!mounted) return;
      final method = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .82,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Bayar ${_money(invoice.remaining)}',
                      style: Theme.of(sheetContext).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  for (final option in available)
                    Card(
                      child: ListTile(
                        title: Text(option['name']!),
                        subtitle: Text(switch (option['id']) {
                          'qris' => 'Pindai QRIS dan masukkan nominal tagihan.',
                          'bank_transfer' =>
                            '${methods['bank_name']} · ${methods['bank_account_number']}\n${methods['bank_account_holder']}',
                          _ =>
                            '${methods['wallet_provider']} · ${methods['wallet_account_number']}\n${methods['wallet_account_holder']}',
                        }),
                        isThreeLine: option['id'] != 'qris',
                        onTap: () => Navigator.pop(sheetContext, option['id']),
                      ),
                    ),
                  if (qrUrl != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(qrUrl,
                          height: 180,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const Text('QRIS gagal dimuat.')),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                      'Tagihan tetap menunggu tinjauan Mitra setelah bukti dikirim.'),
                ],
              ),
            ),
          ),
        ),
      );
      if (method == null || !mounted) return;
      final proof = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (proof == null || !mounted) return;
      await repository.submitPaymentProof(
        invoice,
        await proof.readAsBytes(),
        method,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bukti dikirim. Tagihan menunggu tinjauan Mitra.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload gagal: $error')));
      }
    }
  }
}
