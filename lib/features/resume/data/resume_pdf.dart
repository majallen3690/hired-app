import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/resume_export.dart';

List<String> _strings(Object? v) => [
      for (final s in (v as List? ?? const []))
        if (pdfSafe('$s').trim().isNotEmpty) pdfSafe('$s').trim(),
    ];

/// A plain, single-column, ATS-friendly resume: real text, standard fonts, simple headings, no tables or images.
Future<Uint8List> buildResumePdf(Map<String, dynamic> resume) async {
  final doc = pw.Document(title: pdfSafe('${resume['name'] ?? 'Resume'}'), author: pdfSafe('${resume['name'] ?? ''}'));
  const ink = PdfColors.black;
  const muted = PdfColors.grey700;

  pw.Widget heading(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 4),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(t.toUpperCase(), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: ink)),
          pw.Divider(thickness: 0.6, color: muted, height: 4),
        ]),
      );

  pw.Widget bullet(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(left: 8, bottom: 2),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('-  ', style: const pw.TextStyle(fontSize: 10)),
          pw.Expanded(child: pw.Text(t, style: const pw.TextStyle(fontSize: 10, lineSpacing: 1.5))),
        ]),
      );

  final skills = _strings(resume['skills']);
  final education = _strings(resume['education']);
  final certs = _strings(resume['certifications']);

  List<pw.Widget> items(String key, String titleKey, String subKey) => [
        for (final raw in (resume[key] as List? ?? const []))
          if (raw is Map) ...[
            pw.SizedBox(height: 5),
            pw.Text(
              [
                pdfSafe('${raw[titleKey] ?? ''}').trim(),
                if (raw[subKey] is String && pdfSafe('${raw[subKey]}').trim().isNotEmpty) pdfSafe('${raw[subKey]}').trim(),
                if (raw[subKey] is List && _strings(raw[subKey]).isNotEmpty) _strings(raw[subKey]).join(', '),
              ].where((e) => e.isNotEmpty).join('  |  '),
              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
            ),
            for (final b in _strings(raw['bullets'])) bullet(b),
          ],
      ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 40),
      build: (_) => [
        pw.Text(pdfSafe('${resume['name'] ?? ''}'), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        if (skills.isNotEmpty) ...[heading('Skills'), pw.Text(skills.join(', '), style: const pw.TextStyle(fontSize: 10, lineSpacing: 1.5))],
        if ((resume['experience'] as List? ?? const []).isNotEmpty) ...[heading('Experience'), ...items('experience', 'company', 'role')],
        if ((resume['projects'] as List? ?? const []).isNotEmpty) ...[heading('Projects'), ...items('projects', 'name', 'tech')],
        if (education.isNotEmpty) ...[heading('Education'), for (final e in education) bullet(e)],
        if (certs.isNotEmpty) ...[heading('Certifications'), for (final c in certs) bullet(c)],
      ],
    ),
  );
  return doc.save();
}
