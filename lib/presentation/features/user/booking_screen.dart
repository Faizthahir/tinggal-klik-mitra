import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/booking_repository.dart';
import '../../../domain/models/property.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.property});
  final Property property;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  DateTime _start = DateTime.now().add(const Duration(days: 1));
  int _months = 1;
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Booking kos')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.property.name,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 18),
        ListTile(
          title: const Text('Tanggal mulai'),
          subtitle: Text(
            MaterialLocalizations.of(context).formatMediumDate(_start),
          ),
          trailing: const Icon(Icons.calendar_month),
          onTap: _chooseDate,
        ),
        DropdownButtonFormField<int>(
          value: _months,
          decoration: const InputDecoration(labelText: 'Durasi sewa'),
          items: const [1, 3, 6, 12]
              .map((n) => DropdownMenuItem(value: n, child: Text('$n bulan')))
              .toList(),
          onChanged: (v) => setState(() => _months = v ?? 1),
        ),
        const SizedBox(height: 18),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Sewa'),
                trailing: Text(_money(widget.property.monthlyPrice * _months)),
              ),
              const ListTile(
                title: Text('Deposit'),
                trailing: Text('Dihitung setelah pemilihan kamar'),
              ),
              const Divider(),
              ListTile(
                title: const Text('Total estimasi'),
                trailing: Text(
                  _money(widget.property.monthlyPrice * _months),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Permintaan booking akan dikonfirmasi pemilik sebelum pembayaran.',
        ),
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const CircularProgressIndicator()
              : const Text('Kirim permintaan booking'),
        ),
      ],
    ),
  );
  Future<void> _chooseDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _start = d);
  }

  String _money(int n) =>
      'Rp ${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final id = await context.read<BookingRepository>().createBooking(
        widget.property.roomId,
        _start,
        _endDate,
      );
      if (mounted)
        showDialog<void>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Permintaan terkirim'),
            content: Text('Booking $id menunggu konfirmasi pemilik.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: const Text('Selesai'),
              ),
            ],
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Booking gagal: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  DateTime get _endDate {
    final targetMonth = DateTime(_start.year, _start.month + _months, 1);
    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    return DateTime(
      targetMonth.year,
      targetMonth.month,
      _start.day.clamp(1, lastDay).toInt(),
    );
  }
}
