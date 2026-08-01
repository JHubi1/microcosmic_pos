import 'dart:math' as math;
import 'dart:typed_data';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../products.dart';
import 'config.dart';
import 'currency.dart';
import 'l10n.dart';

pw.Document generatePrimaryPdf({
  required Map<Product, int> selected,
  required pw.ThemeData theme,
  required Map<String, Object?> config,
  required Uint8List? headerPng,
  required Uint8List? footerJpeg,
  required int serial,
  required DateTime issueTime,
}) {
  final l10n = L10n.instance;

  var magnitude = 2;
  for (var value in selected.values) {
    magnitude = math.max(
      magnitude,
      NumberFormat.decimalPattern(l10n.locale).format(value).length,
    );
  }

  var hasPrice = selected.entries.any((e) => e.key.price != null);
  final netPriceTotal = hasPrice
      ? selected.entries
            .map((e) => e.key.priceOrZero * e.value)
            .fold<Cash>(Cash(0, defaultCurrency), (a, b) => a + b)
      : Cash(0, defaultCurrency);
  final taxValue = Tax.calculateTax(selected);
  hasPrice =
      hasPrice || taxValue.product.isNotEmpty || taxValue.total.isNotEmpty;
  final priceTotal =
      netPriceTotal +
      taxValue.product.entries.fold<Cash>(
        Cash(0, defaultCurrency),
        (previousValue, element) => previousValue + element.value,
      ) +
      taxValue.total.entries.fold<Cash>(
        Cash(0, defaultCurrency),
        (previousValue, element) => previousValue + element.value,
      );

  final countTotal = selected.entries
      .map((e) => e.value)
      .fold<int>(0, (a, b) => a + b);

  final includeSignature = selected.entries.any((e) => e.key.requireSignature);

  final scale = 8 / config.get("pageWidth", 7.22);
  final pdf = pw.Document(theme: theme)
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat(
          config.get("pageWidth", 7.22) * PdfPageFormat.cm,
          config.get("pageHeight", 100) * PdfPageFormat.cm,
          marginAll: 0,
        ),
        build: (pw.Context context) {
          return [
            if (headerPng != null) ...[
              pw.Center(
                child: pw.Image(
                  pw.MemoryImage(headerPng),
                  width:
                      Products.instance.brand.images.headerWidth *
                      scale *
                      PdfPageFormat.cm,
                ),
              ),
              pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),
            ],

            ...Products.instance.brand.formatHeaderLine().map(
              (line) => pw.Center(
                child: pw.Text(
                  line,
                  style: pw.TextStyle(
                    fontSize: 12 * scale,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ),
            ),
            pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),

            ...selected.entries.map((e) {
              final product = e.key;
              final quantity = e.value;

              final noteText = product.note;
              final noteTextFormatted = noteText
                  ?.replaceFirst(RegExp(r"^\+"), "")
                  .trim();

              return pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    "${NumberFormat.decimalPattern(l10n.locale).format(quantity).padLeft(magnitude)}\u00D7 ",
                    style: pw.TextStyle(fontSize: 9 * scale),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      mainAxisSize: pw.MainAxisSize.min,
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          product.format().toUpperCase(),
                          style: pw.TextStyle(fontSize: 9 * scale),
                        ),
                        if (noteTextFormatted != null &&
                            noteTextFormatted.isNotEmpty)
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                noteText!.startsWith("+") ? "+ " : "| ",
                                style: pw.TextStyle(fontSize: 7 * scale),
                              ),
                              pw.Expanded(
                                child: pw.Text(
                                  noteTextFormatted,
                                  style: pw.TextStyle(fontSize: 7 * scale),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (product.price != null)
                    pw.Text(
                      " ${(product.price! * quantity).format()}",
                      style: pw.TextStyle(fontSize: 9 * scale),
                    ),
                ],
              );
            }),
            if (taxValue.product.isNotEmpty || taxValue.total.isNotEmpty) ...[
              pw.Align(
                alignment: pw.AlignmentDirectional.centerEnd,
                child: pw.Text(
                  "-" * 7,
                  style: pw.TextStyle(fontSize: 9 * scale),
                ),
              ),
              pw.Align(
                alignment: pw.AlignmentDirectional.centerEnd,
                child: pw.Text(
                  netPriceTotal.format(),
                  style: pw.TextStyle(fontSize: 9 * scale),
                ),
              ),
              ...taxValue.product.entries.map((e) {
                return pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        "${e.key.name} ${e.key.type()}",
                        style: pw.TextStyle(fontSize: 9 * scale),
                      ),
                    ),
                    pw.Text(
                      " + ${e.value.format()}",
                      style: pw.TextStyle(fontSize: 9 * scale),
                    ),
                  ],
                );
              }),
              ...taxValue.total.entries.map((e) {
                return pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        "${e.key.name} ${e.key.type()} (${l10n["onTotal"]})",
                        style: pw.TextStyle(fontSize: 9 * scale),
                      ),
                    ),
                    pw.Text(
                      " ${e.value.format()}",
                      style: pw.TextStyle(fontSize: 9 * scale),
                    ),
                  ],
                );
              }),
            ],
            if (hasPrice || config.get("totalOnNoPrice", false)) ...[
              pw.Align(
                alignment: pw.AlignmentDirectional.centerEnd,
                child: pw.Text(
                  "-" * 7,
                  style: pw.TextStyle(fontSize: 9 * scale),
                ),
              ),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      "${l10n["totalIn"]} ${config.get("currency", "EUR")}",
                      style: pw.TextStyle(fontSize: 9 * scale),
                    ),
                  ),
                  pw.Text(
                    " ${priceTotal.format()}",
                    style: pw.TextStyle(fontSize: 9 * scale),
                  ),
                ],
              ),
              pw.Text(
                "${NumberFormat.decimalPattern(l10n.locale).format(countTotal)} ${l10n["itemCount"]}",
                style: pw.TextStyle(fontSize: 9 * scale),
              ),
            ],

            if (footerJpeg != null) ...[
              pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),
              pw.Center(
                child: pw.Image(
                  pw.MemoryImage(footerJpeg),
                  width:
                      Products.instance.brand.images.footerWidth *
                      scale *
                      PdfPageFormat.cm,
                ),
              ),
            ],

            if (includeSignature) ...[
              pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),
              pw.Stack(
                alignment: pw.AlignmentDirectional.bottomStart,
                children: [
                  pw.Text(
                    "X",
                    style: pw.TextStyle(
                      fontSize: 21 * scale,
                      color: PdfColors.grey300,
                    ),
                  ),
                  pw.Padding(
                    padding: pw.EdgeInsetsDirectional.only(
                      top:
                          pw.Theme.of(context).defaultTextStyle.height! *
                          21 *
                          scale,
                    ),
                    child: pw.Divider(
                      height: 0.7 * scale,
                      thickness: 0.7 * scale,
                      color: PdfColors.black,
                    ),
                  ),
                ],
              ),
              pw.Align(
                alignment: pw.AlignmentDirectional.centerEnd,
                child: pw.Text(
                  l10n["signature"],
                  style: pw.TextStyle(
                    fontSize: 7 * scale,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ),
            ],

            if (Products.instance.brand.footerLine != null) ...[
              pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),
              ...Products.instance.brand.formatFooterLine()!.map(
                (line) => pw.Center(
                  child: pw.Text(
                    line,
                    style: pw.TextStyle(
                      fontSize: 7 * scale,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                ),
              ),
            ],

            pw.Text("\n", style: pw.TextStyle(fontSize: 9 * scale)),
            pw.Center(
              child: pw.Text(
                "${l10n["transactionNumber"]} $serial",
                style: pw.TextStyle(
                  fontSize: 7 * scale,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ),
            pw.Center(
              child: pw.Text(
                "${l10n["start"]} ${DateFormat.yMd(l10n.locale).toPadded().add_Hms().format(issueTime)}",
                style: pw.TextStyle(
                  fontSize: 7 * scale,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ),
            pw.Center(
              child: pw.Text(
                "${l10n["issue"]} ${DateFormat.yMd(l10n.locale).toPadded().add_Hms().format(DateTime.now())}",
                style: pw.TextStyle(
                  fontSize: 7 * scale,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ),
          ];
        },
      ),
    );

  return pdf;
}
