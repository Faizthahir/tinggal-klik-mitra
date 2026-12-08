import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../domain/models/invoice.dart';

class DocumentService {
  DocumentService._();
  static final _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static Future<void> printInvoice(
    Invoice invoice, {
    required String tenant,
    required String property,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Kwitansi Tinggal Klik Mitra',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 24),
            pw.Text('Penghuni: $tenant'),
            pw.Text('Properti: $property'),
            pw.Text('Periode: ${invoice.period.substring(0, 10)}'),
            pw.Text('Jatuh tempo: ${invoice.dueAt.substring(0, 10)}'),
            pw.Divider(),
            pw.Text('Total tagihan: ${_rupiah.format(invoice.total)}'),
            pw.Text('Terbayar: ${_rupiah.format(invoice.paidAmount)}'),
            pw.Text('Sisa: ${_rupiah.format(invoice.remaining)}'),
            pw.SizedBox(height: 28),
            pw.Text('Dokumen dibuat dari aplikasi Tinggal Klik Mitra.'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => document.save());
  }

  static Future<void> printTenancyAgreement({
    required String tenant,
    required String owner,
    required String property,
    required String room,
    required DateTime start,
    required DateTime end,
    required int rent,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'Perjanjian Sewa Kos',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 16),
          pw.Text('Pemilik: $owner'),
          pw.Text('Penyewa: $tenant'),
          pw.Text('Properti: $property'),
          pw.Text('Kamar: $room'),
          pw.Text(
            'Masa sewa: ${DateFormat('d MMM yyyy', 'id_ID').format(start)} s.d. ${DateFormat('d MMM yyyy', 'id_ID').format(end)}',
          ),
          pw.Text('Nilai sewa bulanan: ${_rupiah.format(rent)}'),
          pw.SizedBox(height: 20),
          pw.Text(
            'Penyewa dan pemilik menyetujui masa sewa, nilai sewa, serta aturan yang disepakati pada listing. Simpan dokumen ini bersama bukti pembayaran.',
          ),
          pw.SizedBox(height: 50),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Penyewa\n\n\n________________'),
              pw.Text('Pemilik\n\n\n________________'),
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => document.save());
  }
}
