import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/day.dart';
import '../domain/report.dart';

const _ink = PdfColor.fromInt(0xFF1D3247);
const _muted = PdfColor.fromInt(0xFF4E647A);
const _soft = PdfColor.fromInt(0xFFD8E9F8);

/// The report on A4, in black and pale blue so it also prints well.
Future<Uint8List> reportPdf(Report report) {
  final document = pw.Document(
    title: 'Resumen del ciclo',
    creator: 'Marea',
    theme: pw.ThemeData(
      defaultTextStyle: const pw.TextStyle(fontSize: 11, color: _ink),
    ),
  );

  pw.Widget title(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 20, bottom: 8),
    child: pw.Text(
      text,
      style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
    ),
  );

  pw.Widget table(List<String>? header, List<List<String>> rows) =>
      pw.TableHelper.fromTextArray(
        headers: header,
        headerCount: header == null ? 0 : 1,
        data: [
          for (final row in rows) [for (final cell in row) printable(cell)],
        ],
        border: const pw.TableBorder(
          horizontalInside: pw.BorderSide(color: _soft),
          bottom: pw.BorderSide(color: _soft),
        ),
        headerDecoration: const pw.BoxDecoration(color: _soft),
        headerStyle: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        headerAlignment: pw.Alignment.centerLeft,
        cellAlignment: pw.Alignment.centerLeft,
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      );

  List<List<String>> pairs(List<(String, String)> list) => [
    for (final (label, value) in list) [label, value],
  ];

  String full(DateTime day) => '${shortDate(day)} de ${day.year}';

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(44),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Hecho con lo anotado en Marea. No es un diagnóstico.',
            style: const pw.TextStyle(fontSize: 9, color: _muted),
          ),
          pw.Text(
            '${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: _muted),
          ),
        ],
      ),
      build: (_) => [
        pw.Text(
          'Resumen del ciclo',
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Del ${full(report.from)} al ${full(report.to)}',
          style: const pw.TextStyle(color: _muted),
        ),
        title('En pocas palabras'),
        table(null, pairs(report.facts)),
        if (report.periods.isNotEmpty) ...[
          title('Períodos'),
          table(
            ['Comienzo', 'Duración', 'Días hasta el siguiente'],
            [
              for (final p in report.periods)
                [full(p.start), p.length, p.cycle],
            ],
          ),
        ],
        if (report.symptoms.isNotEmpty) ...[
          title('Síntomas'),
          table(['Síntoma', 'Días en que lo anotó'], pairs(report.symptoms)),
        ],
        if (report.intimacy.isNotEmpty) ...[
          title('Relaciones'),
          table(['Día', 'Protección'], pairs(report.intimacy)),
        ],
        if (report.medicines.isNotEmpty) ...[
          title('Medicamentos actuales'),
          table(['Nombre', 'Cómo lo toma'], pairs(report.medicines)),
        ],
      ],
    ),
  );
  return document.save();
}

/// The built-in fonts only have Western letters. Anything else, such as an
/// emoji in a medicine's name, is left out instead of breaking the document.
String printable(String text) => String.fromCharCodes(
  text.runes.where((c) => c >= 0x20 && c < 0x7F || c >= 0xA0 && c <= 0xFF),
).trim();
