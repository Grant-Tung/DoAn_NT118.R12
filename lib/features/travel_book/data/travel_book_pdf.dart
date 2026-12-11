import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../trip_detail/data/trip_models.dart';
import 'travel_book_models.dart';

/// Xuất sách ảnh thành PDF (client-side, package `pdf`).
/// Font BeVietnamPro (đã có trong assets/fonts) để hiển thị đúng dấu tiếng
/// Việt — nếu load font thất bại (vd: môi trường test) thì fallback về
/// Helvetica (mất dấu, chỉ để kiểm thử không crash).
Future<Uint8List> buildTravelBookPdf(
  Trip trip,
  List<TravelBookPage> pages,
) async {
  pw.Font regular;
  pw.Font bold;
  try {
    final regData = await rootBundle.load(
      'assets/fonts/BeVietnamPro-Regular.ttf',
    );
    final boldData = await rootBundle.load(
      'assets/fonts/BeVietnamPro-Bold.ttf',
    );
    regular = pw.Font.ttf(regData);
    bold = pw.Font.ttf(boldData);
  } catch (_) {
    regular = pw.Font.helvetica();
    bold = pw.Font.helveticaBold();
  }

  final totalSpent = trip.expenses.fold<int>(0, (s, e) => s + e.amountVnd);
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);
  final doc = pw.Document(theme: theme);
  final primary = PdfColor.fromHex('10A3FE');
  final dark = PdfColor.fromHex('0A0F1D');

  String vnd(int v) => '${v.toString()} VND';

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(24),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'TRAVELPLANNER',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  trip.title,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 26,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  trip.dateRangeLabel,
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 13),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  trip.destinations.join(' · '),
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 12),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Thống kê chuyến đi',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: dark,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _statCell('Số ngày', '${trip.dayCount}'),
              _statCell('Điểm đến', '${trip.activities.length}'),
              _statCell('Thành viên', '${trip.members.length}'),
              _statCell('Tổng chi', vnd(totalSpent)),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Kỷ niệm',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: dark,
            ),
          ),
          pw.SizedBox(height: 8),
          if (trip.memoryLabels.isEmpty)
            pw.Text('Chưa có kỷ niệm nào trong chuyến đi này.')
          else
            ...trip.memoryLabels.map((m) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Text('• $m'),
                )),
        ],
      ),
    ),
  );

  // 1 trang cho mỗi trang sách đã dựng (ngày + kỷ niệm).
  for (final page in pages) {
    if (page.layout == 'cover' || page.layout == 'stats') continue;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(
            page.layout == 'day'
                ? (page.slots.firstOrNull?.title ?? 'Ngày')
                : page.layout == 'memories'
                    ? 'Kỷ niệm'
                    : 'Trang sách',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: dark,
            ),
          ),
          pw.SizedBox(height: 12),
          ...page.slots
              .where((s) => s.type != 'day')
              .map(
                (s) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 8),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (s.title.isNotEmpty)
                        pw.Text(
                          s.title,
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      if (s.subtitle.isNotEmpty)
                        pw.Text(
                          s.subtitle,
                          style: const pw.TextStyle(
                            fontSize: 11,
                            color: PdfColors.grey700,
                          ),
                        ),
                      if (s.value.isNotEmpty && s.type == 'text')
                        pw.Text(
                          'Chi phí: ${vnd(int.tryParse(s.value) ?? 0)}',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  return doc.save();
}

pw.Widget _statCell(String label, String value) => pw.Expanded(
  child: pw.Container(
    margin: const pw.EdgeInsets.only(right: 8),
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      color: PdfColor.fromHex('EFF9FF'),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  ),
);
