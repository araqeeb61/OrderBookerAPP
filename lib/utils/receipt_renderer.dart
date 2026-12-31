import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/models.dart';
import 'format.dart';
import 'image_helper.dart';

class ReceiptRenderer {
  ReceiptRenderer._();

  static String buildReceiptSummaryText(SaleRecord sale, BusinessSettings settings) {
    final cur = settings.currencySymbol;
    final parts = <String>[
      settings.businessName,
      'Receipt: ${sale.receiptNo}',
      'Date: ${formatDateTime(sale.createdAt)}',
      'Customer: ${sale.customerName} (${sale.customerPhone})',
      if (sale.customerAddress.isNotEmpty) 'Address: ${sale.customerAddress}',
      'Item: ${sale.productName} (${sale.productCode}) × ${sale.quantity}',
      'Original Price: ${formatCurrency(sale.originalPrice, cur)}',
      'Sold Price: ${formatCurrency(sale.soldPrice, cur)}',
      'Discount: ${formatCurrency(sale.discountAmount, cur)} (${sale.discountPercent.toStringAsFixed(1)}%)',
      'Paid: ${formatCurrency(sale.totalPaid, cur)} (${sale.paymentMode})',
      'Balance Due on Delivery: ${formatCurrency(sale.balanceDue, cur)}',
      if (sale.paymentDescription.isNotEmpty) 'Note: ${sale.paymentDescription}',
    ];
    return parts.join('\n');
  }

  /// Renders a high-resolution PNG receipt image using Flutter Canvas,
  /// matching the web receiptCanvas.ts layout with centered logo watermark.
  static Future<Uint8List> renderReceiptToPng(
    SaleRecord sale,
    BusinessSettings settings,
  ) async {
    const double width = 920;
    const double padX = 64;
    const double contentW = width - padX * 2;
    const double dpr = 2.0;
    final cur = settings.currencySymbol.isEmpty ? r'$' : settings.currencySymbol;

    ui.Image? logoImage;
    final logoBytes = await decodeImageSourceBytes(settings.logoDataUrl);
    if (logoBytes != null) {
      try {
        final codec = await ui.instantiateImageCodec(logoBytes);
        final frame = await codec.getNextFrame();
        logoImage = frame.image;
      } catch (_) {
        logoImage = null;
      }
    }

    int countLines(String text, TextStyle style, double maxW) {
      if (text.trim().isEmpty) return 0;
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxW);
      return tp.computeLineMetrics().length;
    }

    final addrLines = countLines(
      sale.customerAddress,
      const TextStyle(fontSize: 18, height: 1.4),
      contentW * 0.58,
    );
    final descLines = countLines(
      sale.paymentDescription,
      const TextStyle(fontSize: 17, height: 1.45),
      contentW,
    );
    final footerLines = countLines(
      settings.receiptFooter,
      const TextStyle(fontSize: 16, height: 1.4),
      contentW,
    );
    final paymentRowsH = sale.payments.isNotEmpty ? 52.0 + sale.payments.length * 42.0 : 0.0;

    final height = 230.0 +
        140.0 +
        addrLines * 26.0 +
        120.0 +
        250.0 +
        (descLines > 0 ? 50.0 + descLines * 26.0 : 0.0) +
        paymentRowsH +
        110.0 +
        footerLines * 24.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr, dpr);

    // White paper
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Outer frame border
    canvas.drawRect(
      Rect.fromLTWH(18, 18, width - 36, height - 36),
      Paint()
        ..color = const Color(0xFFDCE2E8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Top teal accent bar
    canvas.drawRect(
      const Rect.fromLTWH(18, 18, width - 36, 10),
      Paint()..color = const Color(0xFF0F4C5C),
    );

    // Helper to draw text
    double drawText(
      String text, {
      required double x,
      required double y,
      required TextStyle style,
      TextAlign align = TextAlign.left,
      double? maxWidth,
    }) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textAlign: align,
      )..layout(maxWidth: maxWidth ?? contentW);
      double dx = x;
      if (align == TextAlign.right) {
        dx = x - tp.width;
      } else if (align == TextAlign.center) {
        dx = x - tp.width / 2;
      }
      tp.paint(canvas, Offset(dx, y));
      return tp.height;
    }

    // Centered watermark
    final wmOpacity = settings.watermarkOpacity.clamp(0.03, 0.22);
    canvas.save();
    if (logoImage != null) {
      const double maxWm = 400;
      final scale = math.min(maxWm / logoImage.width, maxWm / logoImage.height);
      final wmW = logoImage.width * scale;
      final wmH = logoImage.height * scale;
      paintImage(
        canvas: canvas,
        rect: Rect.fromLTWH((width - wmW) / 2, (height - wmH) / 2 - 10, wmW, wmH),
        image: logoImage,
        fit: BoxFit.contain,
        opacity: wmOpacity,
      );
    } else {
      canvas.translate(width / 2, height / 2);
      canvas.rotate(-math.pi / 7);
      final tp = TextPainter(
        text: TextSpan(
          text: (settings.businessName.isEmpty ? 'RECEIPT' : settings.businessName)
              .toUpperCase(),
          style: TextStyle(
            fontSize: 52,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F4C5C).withValues(alpha: wmOpacity),
            letterSpacing: 3,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: width * 0.85);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }
    canvas.restore();

    double y = 58;

    // Header logo + business name
    double titleX = padX;
    if (logoImage != null) {
      const double maxH = 58;
      final scale = math.min(maxH / logoImage.height, 84 / logoImage.width);
      final lw = logoImage.width * scale;
      final lh = logoImage.height * scale;
      paintImage(
        canvas: canvas,
        rect: Rect.fromLTWH(padX, y + 4, lw, lh),
        image: logoImage,
        fit: BoxFit.contain,
      );
      titleX = padX + 94;
    }

    drawText(
      settings.businessName.isEmpty ? 'Business Receipt' : settings.businessName,
      x: titleX,
      y: y,
      style: const TextStyle(
        fontSize: 31,
        fontWeight: FontWeight.w800,
        color: Color(0xFF0F172A),
      ),
      maxWidth: width - titleX - 240,
    );

    if (settings.tagline.isNotEmpty) {
      drawText(
        settings.tagline,
        x: titleX,
        y: y + 40,
        style: const TextStyle(fontSize: 17, color: Color(0xFF475569)),
        maxWidth: width - titleX - 240,
      );
    }

    final contactBits = [settings.phone, settings.address]
        .where((e) => e.trim().isNotEmpty)
        .join('  ·  ');
    if (contactBits.isNotEmpty) {
      drawText(
        contactBits,
        x: titleX,
        y: y + 66,
        style: const TextStyle(fontSize: 15, color: Color(0xFF64748B)),
        maxWidth: width - titleX - 240,
      );
    }

    // Right badge
    drawText(
      sale.receiptNo,
      x: width - padX,
      y: y + 4,
      align: TextAlign.right,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Color(0xFF0F4C5C),
      ),
    );
    drawText(
      sale.deliveryStatus == 'delivered' && sale.balanceDue <= 0
          ? 'PAID · DELIVERED'
          : getPaymentStatusLabel(sale.paymentStatus).toUpperCase(),
      x: width - padX,
      y: y + 30,
      align: TextAlign.right,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: sale.balanceDue <= 0 ? const Color(0xFF15803D) : const Color(0xFFB45309),
      ),
    );

    y += 108;
    canvas.drawLine(
      Offset(padX, y),
      Offset(width - padX, y),
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeWidth = 1.5,
    );

    // Customer & Date
    y += 28;
    drawText(
      'Billed To',
      x: padX,
      y: y,
      style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
    );
    drawText(
      'Issued Date',
      x: width - padX,
      y: y,
      align: TextAlign.right,
      style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
    );

    y += 24;
    drawText(
      sale.customerName,
      x: padX,
      y: y,
      style: const TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w700,
        color: Color(0xFF0F172A),
      ),
    );
    drawText(
      formatDateTime(sale.createdAt),
      x: width - padX,
      y: y + 4,
      align: TextAlign.right,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFF0F172A),
      ),
    );

    y += 32;
    drawText(
      sale.customerPhone,
      x: padX,
      y: y,
      style: const TextStyle(fontSize: 18, color: Color(0xFF334155)),
    );
    if (sale.deliveredAt != null) {
      drawText(
        'Delivered: ${formatDateTime(sale.deliveredAt!)}',
        x: width - padX,
        y: y + 2,
        align: TextAlign.right,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF15803D),
        ),
      );
    }

    if (sale.customerAddress.isNotEmpty) {
      y += 28;
      final h = drawText(
        sale.customerAddress,
        x: padX,
        y: y,
        style: const TextStyle(fontSize: 17, color: Color(0xFF475569), height: 1.4),
        maxWidth: contentW * 0.58,
      );
      y += h;
    } else {
      y += 24;
    }

    // Item table header
    y += 28;
    canvas.drawRect(
      Rect.fromLTWH(padX, y, contentW, 44),
      Paint()..color = const Color(0xFFF1F5F9),
    );
    drawText(
      'Product & Code',
      x: padX + 16,
      y: y + 12,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
    );
    drawText(
      'Qty',
      x: padX + contentW * 0.62,
      y: y + 12,
      align: TextAlign.center,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
    );
    drawText(
      'Original',
      x: padX + contentW * 0.80,
      y: y + 12,
      align: TextAlign.right,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
    );
    drawText(
      'Sold Price',
      x: width - padX - 16,
      y: y + 12,
      align: TextAlign.right,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
    );

    // Item row
    y += 62;
    drawText(
      sale.productName,
      x: padX + 16,
      y: y,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
      maxWidth: contentW * 0.54,
    );
    drawText(
      sale.productCode,
      x: padX + 16,
      y: y + 26,
      style: const TextStyle(fontSize: 15, color: Color(0xFF64748B)),
    );
    drawText(
      sale.quantity.toString(),
      x: padX + contentW * 0.62,
      y: y + 4,
      align: TextAlign.center,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
    );
    drawText(
      formatCurrency(sale.originalPrice, cur),
      x: padX + contentW * 0.80,
      y: y + 4,
      align: TextAlign.right,
      style: const TextStyle(fontSize: 18, color: Color(0xFF64748B)),
    );
    drawText(
      formatCurrency(sale.soldPrice, cur),
      x: width - padX - 16,
      y: y + 4,
      align: TextAlign.right,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
    );

    y += 66;
    canvas.drawLine(
      Offset(padX, y),
      Offset(width - padX, y),
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeWidth = 1.5,
    );

    // Totals
    void summaryLine(String label, String value, {Color color = const Color(0xFF0F172A), bool bold = false}) {
      y += 32;
      drawText(
        label,
        x: padX + contentW * 0.38,
        y: y,
        style: TextStyle(
          fontSize: bold ? 19 : 17,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: bold ? const Color(0xFF0F172A) : const Color(0xFF475569),
        ),
      );
      drawText(
        value,
        x: width - padX - 16,
        y: y,
        align: TextAlign.right,
        style: TextStyle(
          fontSize: bold ? 20 : 18,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          color: color,
        ),
      );
    }

    summaryLine('Original Price', formatCurrency(sale.originalPrice, cur), color: const Color(0xFF475569));
    final discLabel = sale.discountAmount >= 0
        ? 'Discount (${sale.discountPercent.toStringAsFixed(1)}%)'
        : 'Price Adjustment (+${sale.discountPercent.abs().toStringAsFixed(1)}%)';
    final discVal = sale.discountAmount >= 0
        ? '- ${formatCurrency(sale.discountAmount, cur)}'
        : '+ ${formatCurrency(sale.discountAmount.abs(), cur)}';
    summaryLine(
      discLabel,
      discVal,
      color: sale.discountAmount >= 0 ? const Color(0xFF15803D) : const Color(0xFF0F172A),
    );
    summaryLine('Final Sold Price', formatCurrency(sale.soldPrice, cur), bold: true);
    summaryLine('Total Paid (Advance / Settled)', formatCurrency(sale.totalPaid, cur), color: const Color(0xFF0F4C5C));

    y += 40;
    final isPaid = sale.balanceDue <= 0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padX + contentW * 0.36, y, contentW * 0.64, 52),
        const Radius.circular(8),
      ),
      Paint()..color = isPaid ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
    );
    drawText(
      isPaid ? 'Balance Due' : 'Balance Due on Delivery',
      x: padX + contentW * 0.39,
      y: y + 14,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: isPaid ? const Color(0xFF166534) : const Color(0xFF92400E),
      ),
    );
    drawText(
      formatCurrency(sale.balanceDue, cur),
      x: width - padX - 16,
      y: y + 12,
      align: TextAlign.right,
      style: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: isPaid ? const Color(0xFF166534) : const Color(0xFF92400E),
      ),
    );
    y += 72;

    if (sale.paymentDescription.isNotEmpty) {
      drawText(
        'Payment Mode: ${sale.paymentMode}',
        x: padX,
        y: y,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
      );
      y += 24;
      final h = drawText(
        sale.paymentDescription,
        x: padX,
        y: y,
        style: const TextStyle(fontSize: 16, color: Color(0xFF334155), height: 1.4),
        maxWidth: contentW,
      );
      y += h + 18;
    }

    if (sale.payments.isNotEmpty) {
      drawText(
        'Payment Log',
        x: padX,
        y: y,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
      );
      y += 26;
      for (final p in sale.payments) {
        final label = '${p.mode} · ${p.note.isNotEmpty ? p.note : p.kind} (${formatDateTime(p.timestamp)})';
        drawText(
          label.length > 72 ? '${label.substring(0, 69)}...' : label,
          x: padX,
          y: y,
          style: const TextStyle(fontSize: 15, color: Color(0xFF334155)),
          maxWidth: contentW - 150,
        );
        drawText(
          formatCurrency(p.amount, cur),
          x: width - padX,
          y: y,
          align: TextAlign.right,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
        );
        y += 32;
      }
      y += 14;
    }

    canvas.drawLine(
      Offset(padX, y),
      Offset(width - padX, y),
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeWidth = 1.5,
    );

    if (settings.receiptFooter.isNotEmpty) {
      y += 22;
      drawText(
        settings.receiptFooter,
        x: width / 2,
        y: y,
        align: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: Color(0xFF475569), height: 1.4),
        maxWidth: contentW,
      );
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage((width * dpr).round(), (height * dpr).round());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Failed to encode receipt image.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Generates a crisp vector PDF receipt for native Android/iOS printing and PDF export.
  static Future<Uint8List> buildReceiptPdf(
    SaleRecord sale,
    BusinessSettings settings,
  ) async {
    final doc = pw.Document();
    final cur = settings.currencySymbol.isEmpty ? r'$' : settings.currencySymbol;
    final logoBytes = await decodeImageSourceBytes(settings.logoDataUrl);
    final logoProvider = logoBytes != null ? pw.MemoryImage(logoBytes) : null;
    final isPaid = sale.balanceDue <= 0;
    final wmOpacity = settings.watermarkOpacity.clamp(0.03, 0.22);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Stack(
            alignment: pw.Alignment.center,
            children: [
              // Watermark
              pw.Opacity(
                opacity: wmOpacity,
                child: logoProvider != null
                    ? pw.Image(logoProvider, width: 220, height: 220, fit: pw.BoxFit.contain)
                    : pw.Transform.rotate(
                        angle: -0.35,
                        child: pw.Text(
                          (settings.businessName.isEmpty ? 'RECEIPT' : settings.businessName)
                              .toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 38,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#0F4C5C'),
                          ),
                        ),
                      ),
              ),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColor.fromHex('#DCE2E8')),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(height: 6, color: PdfColor.fromHex('#0F4C5C')),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(24),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Row(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  if (logoProvider != null)
                                    pw.Container(
                                      width: 44,
                                      height: 44,
                                      margin: const pw.EdgeInsets.only(right: 12),
                                      child: pw.Image(logoProvider, fit: pw.BoxFit.contain),
                                    ),
                                  pw.Column(
                                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                                    children: [
                                      pw.Text(
                                        settings.businessName,
                                        style: pw.TextStyle(
                                          fontSize: 18,
                                          fontWeight: pw.FontWeight.bold,
                                        ),
                                      ),
                                      if (settings.tagline.isNotEmpty)
                                        pw.Text(
                                          settings.tagline,
                                          style: const pw.TextStyle(
                                            fontSize: 10,
                                            color: PdfColors.grey700,
                                          ),
                                        ),
                                      pw.Text(
                                        [settings.phone, settings.address]
                                            .where((e) => e.isNotEmpty)
                                            .join(' · '),
                                        style: const pw.TextStyle(
                                          fontSize: 9,
                                          color: PdfColors.grey600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Text(
                                    sale.receiptNo,
                                    style: pw.TextStyle(
                                      fontSize: 10,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColor.fromHex('#0F4C5C'),
                                    ),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    isPaid && sale.deliveryStatus == 'delivered'
                                        ? 'PAID IN FULL · DELIVERED'
                                        : getPaymentStatusLabel(sale.paymentStatus).toUpperCase(),
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                      color: isPaid
                                          ? PdfColor.fromHex('#15803D')
                                          : PdfColor.fromHex('#B45309'),
                                    ),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    formatDateTime(sale.createdAt),
                                    style: const pw.TextStyle(
                                      fontSize: 8.5,
                                      color: PdfColors.grey600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 16),
                          pw.Divider(color: PdfColors.grey300),
                          pw.SizedBox(height: 12),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('Customer',
                                      style: const pw.TextStyle(
                                          fontSize: 9, color: PdfColors.grey600)),
                                  pw.SizedBox(height: 2),
                                  pw.Text(sale.customerName,
                                      style: pw.TextStyle(
                                          fontSize: 12, fontWeight: pw.FontWeight.bold)),
                                  pw.Text(sale.customerPhone,
                                      style: const pw.TextStyle(fontSize: 9.5)),
                                  if (sale.customerAddress.isNotEmpty)
                                    pw.Text(sale.customerAddress,
                                        style: const pw.TextStyle(
                                            fontSize: 9, color: PdfColors.grey700)),
                                ],
                              ),
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Text('Order & Delivery',
                                      style: const pw.TextStyle(
                                          fontSize: 9, color: PdfColors.grey600)),
                                  pw.SizedBox(height: 2),
                                  pw.Text(
                                    sale.deliveryStatus == 'delivered'
                                        ? 'Delivered'
                                        : 'Pending Delivery',
                                    style: pw.TextStyle(
                                        fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                                  ),
                                  pw.Text('Mode: ${sale.paymentMode}',
                                      style: const pw.TextStyle(fontSize: 9)),
                                ],
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 18),
                          pw.Table(
                            border: pw.TableBorder.all(color: PdfColors.grey300),
                            columnWidths: {
                              0: const pw.FlexColumnWidth(4),
                              1: const pw.FlexColumnWidth(1),
                              2: const pw.FlexColumnWidth(1.6),
                              3: const pw.FlexColumnWidth(1.8),
                            },
                            children: [
                              pw.TableRow(
                                decoration:
                                    const pw.BoxDecoration(color: PdfColors.grey100),
                                children: [
                                  _pdfCell('Product', bold: true),
                                  _pdfCell('Qty', bold: true, align: pw.TextAlign.center),
                                  _pdfCell('Original', bold: true, align: pw.TextAlign.right),
                                  _pdfCell('Sold Price', bold: true, align: pw.TextAlign.right),
                                ],
                              ),
                              pw.TableRow(
                                children: [
                                  _pdfCell('${sale.productName}\n${sale.productCode}'),
                                  _pdfCell('${sale.quantity}', align: pw.TextAlign.center),
                                  _pdfCell(formatCurrency(sale.originalPrice, cur),
                                      align: pw.TextAlign.right),
                                  _pdfCell(formatCurrency(sale.soldPrice, cur),
                                      bold: true, align: pw.TextAlign.right),
                                ],
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 16),
                          pw.Align(
                            alignment: pw.Alignment.centerRight,
                            child: pw.SizedBox(
                              width: 220,
                              child: pw.Column(
                                children: [
                                  _pdfTotalRow('Original Price',
                                      formatCurrency(sale.originalPrice, cur)),
                                  _pdfTotalRow(
                                    sale.discountAmount >= 0
                                        ? 'Discount (${sale.discountPercent.toStringAsFixed(1)}%)'
                                        : 'Price Adjustment',
                                    sale.discountAmount >= 0
                                        ? '- ${formatCurrency(sale.discountAmount, cur)}'
                                        : '+ ${formatCurrency(sale.discountAmount.abs(), cur)}',
                                  ),
                                  pw.Divider(color: PdfColors.grey300),
                                  _pdfTotalRow('Final Sold Price',
                                      formatCurrency(sale.soldPrice, cur),
                                      bold: true),
                                  _pdfTotalRow('Total Paid',
                                      formatCurrency(sale.totalPaid, cur)),
                                  pw.SizedBox(height: 6),
                                  pw.Container(
                                    padding: const pw.EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 7),
                                    decoration: pw.BoxDecoration(
                                      color: isPaid
                                          ? PdfColor.fromHex('#F0FDF4')
                                          : PdfColor.fromHex('#FFFBEB'),
                                      borderRadius: pw.BorderRadius.circular(4),
                                    ),
                                    child: _pdfTotalRow(
                                      isPaid ? 'Balance Due' : 'Balance on Delivery',
                                      formatCurrency(sale.balanceDue, cur),
                                      bold: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (sale.payments.isNotEmpty) ...[
                            pw.SizedBox(height: 16),
                            pw.Text('Payment History',
                                style: pw.TextStyle(
                                    fontSize: 10, fontWeight: pw.FontWeight.bold)),
                            pw.SizedBox(height: 6),
                            ...sale.payments.map(
                              (p) => pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                child: pw.Row(
                                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                  children: [
                                    pw.Expanded(
                                      child: pw.Text(
                                        '${p.mode} · ${p.note.isNotEmpty ? p.note : p.kind} (${formatDateTime(p.timestamp)})',
                                        style: const pw.TextStyle(
                                            fontSize: 8.5, color: PdfColors.grey700),
                                      ),
                                    ),
                                    pw.Text(
                                      formatCurrency(p.amount, cur),
                                      style: pw.TextStyle(
                                          fontSize: 9, fontWeight: pw.FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (settings.receiptFooter.isNotEmpty) ...[
                            pw.SizedBox(height: 22),
                            pw.Divider(color: PdfColors.grey300),
                            pw.SizedBox(height: 8),
                            pw.Center(
                              child: pw.Text(
                                settings.receiptFooter,
                                textAlign: pw.TextAlign.center,
                                style: const pw.TextStyle(
                                    fontSize: 9, color: PdfColors.grey600),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfCell(String text,
      {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.Widget _pdfTotalRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
