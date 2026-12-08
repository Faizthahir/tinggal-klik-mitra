import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/survey_repository.dart';
import '../../../domain/models/property.dart';

class SurveyScreen extends StatefulWidget {
  const SurveyScreen({super.key, required this.property});
  final Property property;
  @override
  State<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends State<SurveyScreen> {
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  final _notes = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jadwalkan survei')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.property.name,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        ListTile(
          title: const Text('Waktu survei'),
          subtitle: Text(
            '${_date.day}/${_date.month}/${_date.year} ${_date.hour.toString().padLeft(2, '0')}:${_date.minute.toString().padLeft(2, '0')}',
          ),
          trailing: const Icon(Icons.event),
          onTap: _choose,
        ),
        TextField(
          controller: _notes,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Catatan untuk pemilik'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const CircularProgressIndicator()
              : const Text('Kirim permintaan'),
        ),
      ],
    ),
  );
  Future<void> _choose() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (time != null)
      setState(
        () => _date = DateTime(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        ),
      );
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await context.read<SurveyRepository>().schedule(
        widget.property.id,
        _date,
        _notes.text,
      );
      if (mounted)
        showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Permintaan terkirim'),
            content: const Text('Pemilik akan mengonfirmasi jadwal survei.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Selesai'),
              ),
            ],
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Jadwal gagal dikirim: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
