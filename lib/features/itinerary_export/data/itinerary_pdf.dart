import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../trip_detail/data/trip_models.dart';

/// Xuất lịch trình chuyến đi ra PDF (client-side, package `pdf`).
/// Font BeVietnamPro (đã có trong assets/fonts) để hiển thị đúng dấu tiếng
/// Việt — nếu load font thất bại (vd: môi trường test) thì fallback về
/// Helvetica (mất dấu, chỉ để kiểm thử không crash).
/// DOCX: không làm — không có package Dart miễn phí đáng tin để tạo .docx
/// đầy đủ định dạng; chỉ hỗ trợ PDF (ghi rõ trong màn xuất + MEMORY.md).
Future<Uint8List> buildItineraryPdf(Trip trip) async {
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

  final theme = pw.ThemeData.withFont(base: regular, bold: bold);
  final doc = pw.Document(theme: theme);
  final primary = PdfColor.fromHex('10A3FE');
  final dark = PdfColor.fromHex('0A0F1D');
  final muted = PdfColor.fromHex('6B7280');

  String vnd(int v) => '$v VND';

  final activitiesByDay = <int, List<TripActivity>>{};
  for (final a in trip.activities) {
    activitiesByDay.putIfAbsent(a.dayIndex, () => []).add(a);
  }
  for (final list in activitiesByDay.values) {
    list.sort((a, b) => a.time.compareTo(b.time));
  }

  final expensesByCategory = <String, int>{};
  for (final e in trip.expenses) {
    expensesByCategory[e.category] =
        (expensesByCategory[e.category] ?? 0) + e.amountVnd;
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'ONDETOUR',
              style: pw.TextStyle(
                color: primary,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'Lịch trình chuyến đi',
              style: pw.TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        child: pw.Text(
          'Xuất từ OnDetour · Trang ${context.pageNumber}/${context.pagesCount}',
          style: pw.TextStyle(color: muted, fontSize: 10),
        ),
      ),
      build: (context) => [
        // Trang bìa / tổng quan
        pw.Text(
          trip.title,
          style: pw.TextStyle(
            fontSize: 26,
            fontWeight: pw.FontWeight.bold,
            color: dark,
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          trip.dateRangeLabel,
          style: pw.TextStyle(fontSize: 14, color: muted),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Điểm đến: ${trip.destinations.join(', ')}',
          style: const pw.TextStyle(fontSize: 13),
        ),
        pw.Text(
          '${trip.dayCount} ngày · ${trip.members.length} người tham gia',
          style: const pw.TextStyle(fontSize: 13),
        ),
        pw.SizedBox(height: 16),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('EFF9FF'),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Ngân sách',
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text('Hạn mức: ${vnd(trip.budgetLimitVnd)}'),
              pw.Text('Đã chi: ${vnd(trip.totalExpenseVnd)}'),
              pw.Text(
                'Mỗi người: ${vnd(trip.perPersonVnd)} '
                '(${trip.expenses.length} khoản chi)',
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 20),
        // Lịch trình theo ngày
        pw.Text(
          'Lịch trình theo ngày',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        for (var day = 1; day <= trip.dayCount; day++) ...[
          pw.Text(
            'Ngày $day',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (!(activitiesByDay[day]?.isNotEmpty ?? false))
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(
                'Chưa có hoạt động nào.',
                style: pw.TextStyle(color: muted, fontSize: 12),
              ),
            )
          else
            for (final a in activitiesByDay[day]!)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(
                      width: 52,
                      child: pw.Text(
                        a.time,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(a.title),
                          pw.Text(
                            '${a.category}'
                            '${a.note != null && a.note!.isNotEmpty ? ' · ${a.note}' : ''}',
                            style: pw.TextStyle(color: muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    pw.Text(vnd(a.costVnd)),
                  ],
                ),
              ),
          pw.SizedBox(height: 6),
        ],
        // Chi tiêu theo danh mục
        pw.SizedBox(height: 12),
        pw.Text(
          'Chi tiêu theo danh mục',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        if (expensesByCategory.isEmpty)
          pw.Text(
            'Chưa có khoản chi nào.',
            style: pw.TextStyle(color: muted, fontSize: 12),
          )
        else
          for (final entry in expensesByCategory.entries)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(entry.key),
                  pw.Text(
                    vnd(entry.value),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
        // Ghi chú
        if (trip.notes.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'Ghi chú',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          for (final n in trip.notes)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Text('• ${n.text}'),
            ),
        ],
      ],
    ),
  );

  return doc.save();
}
