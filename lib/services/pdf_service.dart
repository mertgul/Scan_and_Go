import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../models/receipt.dart';
import '../providers/localization_provider.dart';
import 'pdf/receipt_pdf_builder.dart';

class PdfService {
  static Future<void> generateAndPrintReceipt(Receipt receipt, LocalizationProvider localization) async {
    final pdf = ReceiptPdfBuilder.buildDocument(receipt, localization);

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Scan_Go_Fis_${receipt.id}.pdf',
    );
  }
}
