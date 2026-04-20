import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/photo_preset.dart';

/// 인화 시트 이미지를 PDF로 감싸 저장 가능한 바이트로 변환한다.
class PdfLayoutService {
  Future<Uint8List> buildPrintSheetPdf({
    required Uint8List sheetImage,
    required PhotoPreset preset,
  }) async {
    final doc = pw.Document();
    final image = pw.MemoryImage(sheetImage);
    final isLargeCard = preset.mmW >= 50 || preset.mmH >= 70;
    // 45×45mm 정사각형 (일본 비자) — 4×6 인치 landscape 캔버스로 6매 배치.
    final isSquare45 = preset.mmW == 45 && preset.mmH == 45;
    final PdfPageFormat pageFormat;
    if (isLargeCard) {
      pageFormat = const PdfPageFormat(
        7 * PdfPageFormat.inch,
        5 * PdfPageFormat.inch,
      );
    } else if (isSquare45) {
      pageFormat = const PdfPageFormat(
        6 * PdfPageFormat.inch,
        4 * PdfPageFormat.inch,
      );
    } else {
      pageFormat = const PdfPageFormat(
        6 * PdfPageFormat.inch,
        4 * PdfPageFormat.inch,
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.zero,
        build: (context) {
          return pw.SizedBox.expand(
            child: pw.Image(image, fit: pw.BoxFit.fill),
          );
        },
      ),
    );

    return doc.save();
  }
}
