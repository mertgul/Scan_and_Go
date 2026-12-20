import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../models/receipt.dart';
import '../../providers/localization_provider.dart';

class ReceiptPdfBuilder {
  static pw.Document buildDocument(Receipt receipt, LocalizationProvider localization) {
    final pdf = pw.Document();
    final isTr = localization.isTurkish;
    final dateStr = '${receipt.date.day}.${receipt.date.month}.${receipt.date.year} ${receipt.date.hour}:${receipt.date.minute.toString().padLeft(2, '0')}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(32),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Column(
                    children: [
                      pw.Text(
                        'SCAN & GO MARKET A.S.',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        isTr ? 'G.I.B. E-ARSIV RESMI MALI FATURA' : 'REVENUE ADMINISTRATION OFFICIAL E-INVOICE',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal900,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'VKN: 8490123456 | Bogazici Vergi Dairesi | Mersis: 0849012345600001',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 14),
                    ],
                  ),
                ),
                pw.Divider(thickness: 1.5, color: PdfColors.grey400),
                pw.SizedBox(height: 10),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      isTr ? 'E-Arsiv Fatura No:' : 'E-Invoice Number:',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
                    pw.Text(
                      'GIB2026${receipt.id.replaceAll(RegExp(r'[^0-9]'), '').padLeft(10, '0').substring(0, 10)}',
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'ETTN (UUID):',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
                    ),
                    pw.Text(
                      'SG26-${receipt.id.hashCode.abs().toString().padLeft(12, '0')}-V4',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      isTr ? 'Fatura Tipi / Senaryo:' : 'Invoice Type / Scenario:',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
                    pw.Text(
                      isTr ? 'E-ARSIV FATURA / PERAKENDE SATIS' : 'E-ARCHIVE / RETAIL SALE',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      isTr ? 'Fis / Siparis No:' : 'Receipt / Order ID:',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
                    pw.Text(
                      receipt.id,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      isTr ? 'Tarih & Saat:' : 'Date & Time:',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
                    pw.Text(
                      dateStr,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      isTr ? 'Odeme Tipi:' : 'Payment Method:',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
                    pw.Text(
                      receipt.paymentMethod,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),
                pw.Divider(thickness: 1, color: PdfColors.grey300),
                pw.SizedBox(height: 12),
                pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Text(
                        isTr ? 'URUN ADI' : 'PRODUCT NAME',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Text(
                        isTr ? 'ADET' : 'QTY',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                      ),
                    ),
                    pw.Expanded(
                      flex: 3,
                      child: pw.Text(
                        isTr ? 'TOPLAM TUTAR' : 'TOTAL PRICE',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Divider(thickness: 1, color: PdfColors.grey300),
                pw.SizedBox(height: 8),
                ...receipt.items.map((item) {
                  final name = isTr ? item.product.turkishName : item.product.name;
                  final cleanName = cleanTurkishChars(name);
                  
                  return pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 6),
                    child: pw.Row(
                      children: [
                        pw.Expanded(
                          flex: 5,
                          child: pw.Text(cleanName, style: const pw.TextStyle(fontSize: 10)),
                        ),
                        pw.Expanded(
                          flex: 2,
                          child: pw.Text('${item.quantity}', style: const pw.TextStyle(fontSize: 10), textAlign: pw.TextAlign.center),
                        ),
                        pw.Expanded(
                          flex: 3,
                          child: pw.Text(
                            '${item.totalOriginalPrice.toStringAsFixed(2)} TL',
                            style: const pw.TextStyle(fontSize: 10),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                pw.SizedBox(height: 20),
                pw.Divider(thickness: 1, color: PdfColors.grey300),
                pw.SizedBox(height: 12),
                pw.Align(
                  alignment: pw.Alignment.topRight,
                  child: pw.Container(
                    width: 250,
                    child: pw.Column(
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(isTr ? 'Ara Toplam:' : 'Subtotal:', style: const pw.TextStyle(fontSize: 10)),
                            pw.Text('${receipt.subtotal.toStringAsFixed(2)} TL', style: const pw.TextStyle(fontSize: 10)),
                          ],
                        ),
                        if (receipt.savings > 0) ...[
                          pw.SizedBox(height: 4),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                isTr ? 'Kampanya Indirimi:' : 'Campaign Discount:',
                                style: pw.TextStyle(fontSize: 10, color: PdfColors.red),
                              ),
                              pw.Text(
                                '-${receipt.savings.toStringAsFixed(2)} TL',
                                style: pw.TextStyle(fontSize: 10, color: PdfColors.red),
                              ),
                            ],
                          ),
                        ],
                        pw.SizedBox(height: 4),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(isTr ? 'KDV (%10):' : 'VAT (10%):', style: const pw.TextStyle(fontSize: 10)),
                            pw.Text('${receipt.tax.toStringAsFixed(2)} TL', style: const pw.TextStyle(fontSize: 10)),
                          ],
                        ),
                        pw.SizedBox(height: 8),
                        pw.Divider(thickness: 1, color: PdfColors.grey300),
                        pw.SizedBox(height: 8),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              isTr ? 'GENEL TOPLAM:' : 'GRAND TOTAL:',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                            ),
                            pw.Text(
                              '${receipt.totalAmount.toStringAsFixed(2)} TL',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: PdfColors.teal800),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                pw.Spacer(),
                pw.Center(
                  child: pw.Text(
                    isTr
                        ? 'Alisverisiniz icin tesekkur ederiz!'
                        : 'Thank you for shopping with us!',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey800,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text(
                    'Scan & Go Turnike Cikis Sistemi ile Dogrulanmistir.',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey500,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return pdf;
  }

  static String cleanTurkishChars(String input) {
    var str = input;
    str = str.replaceAll('ı', 'i');
    str = str.replaceAll('İ', 'I');
    str = str.replaceAll('ğ', 'g');
    str = str.replaceAll('Ğ', 'G');
    str = str.replaceAll('ü', 'u');
    str = str.replaceAll('Ü', 'U');
    str = str.replaceAll('ş', 's');
    str = str.replaceAll('Ş', 'S');
    str = str.replaceAll('ö', 'o');
    str = str.replaceAll('Ö', 'O');
    str = str.replaceAll('ç', 'c');
    str = str.replaceAll('Ç', 'C');
    return str;
  }
}
