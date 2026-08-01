import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ascii_art_converter/ascii_art_converter.dart';
import 'package:dart_console/dart_console.dart';
import 'package:drift/drift.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:json_schema/json_schema.dart';
import 'package:microcosmic_pos/asset_integrity.dart';
import 'package:microcosmic_pos/products.dart';
import 'package:microcosmic_pos/transaction_store/transaction_store.dart';
import 'package:microcosmic_pos/utils/ansi.dart';
import 'package:microcosmic_pos/utils/config.dart';
import 'package:microcosmic_pos/utils/currency.dart';
import 'package:microcosmic_pos/utils/l10n.dart';
import 'package:microcosmic_pos/utils/pdf.dart';
import 'package:microcosmic_pos/widgets/enter_to_continue.dart';
import 'package:microcosmic_pos/widgets/widgets.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:yaml/yaml.dart';

void main() async {
  final console = Console.scrolling();
  AnsiControl.fullscreenBufferStart(console);

  var exitState = false;

  final width = console.windowWidth / 2;
  final widthLong = width.ceil();

  Directory.current = File(Platform.script.toFilePath()).parent;
  final integrityMismatches = await checkAssetIntegrity();
  if (integrityMismatches.isNotEmpty) {
    final l10n = !integrityMismatches.keys.any((f) => f.contains("l10n"))
        ? await L10n.load(Directory("assets/l10n"))
        : null;

    final message =
        l10n?["assetIntegrityCheckFailedPleaseRevertChangesOrContactAnAdministrator"] ??
        "Asset integrity check failed, please revert changes or contact an administrator.";

    await AnsiControl.fullscreenBufferEnd(
      console,
      "$message\n${integrityMismatches.entries.map((e) => "- ${e.key}: ${e.value.state}").join("\n")}",
      true,
    );
  }

  final resultFile = File("receipt.pdf");
  final serialFile = await File("data/serial.txt").create(recursive: true);

  late final Map<String, Object?> config;
  final configFile = File("config.json");
  if (!(await configFile.exists())) {
    await configFile.writeAsString(
      JsonEncoder.withIndent(
        " " * 4,
      ).convert({r"$schema": "./assets/schemas/config.schema.json"}),
    );
  }
  try {
    config = Map<String, Object?>.from(
      jsonDecode(await configFile.readAsString()),
    );
  } catch (_) {
    config = {};
  }

  defaultCurrency = Currency.fromCode(config.get("currency", "EUR"));

  final l10n = await L10n.load(Directory("assets/l10n"), config);
  AnsiControl.setTitle(console, l10n["microcosmicPOS"]);

  try {
    transactionStore = TransactionStore();
    await transactionStore.ensureOpen();
  } catch (e) {
    await AnsiControl.fullscreenBufferEnd(
      console,
      "${l10n["failedToLoadTransactionStorePleaseContactAnAdministrator"]}\n${AnsiEscape.faint.format(e.toString())}",
      true,
    );
  }

  if (!console.hasTerminal) {
    await AnsiControl.fullscreenBufferEnd(
      console,
      l10n["programIsNotOpenedInAnInteractiveTerminalPleaseContactAnAdministrator"],
      true,
    );
  }

  final productsSchema = JsonSchema.create(
    jsonDecode(
      await File("assets/schemas/products.schema.json").readAsString(),
    ),
  );
  Map<String, Object?> products;
  try {
    final productsFile = File("data/products.yaml");
    if (!(await productsFile.exists())) {
      await productsFile.writeAsString(
        "\$schema: ../assets/schemas/products.schema.json\n",
      );
    }

    final productsTmp = loadYaml(
      await productsFile.readAsString(),
      recover: true,
    );

    final productsValidation = productsSchema.validate(productsTmp);
    if (!productsValidation.isValid) {
      await AnsiControl.fullscreenBufferEnd(
        console,
        "${l10n["failedToLoadProductsPleaseContactAnAdministrator"]}\n${productsValidation.errors.map((e) => "- ${e.message} (@/${e.instancePath.replaceFirst(RegExp("^/"), "")})").join("\n")}",
        true,
      );
    }

    products = Map.from(productsTmp);
    Products.instance = Products.fromJson(products);
  } on YamlException catch (e) {
    await AnsiControl.fullscreenBufferEnd(
      console,
      "${l10n["failedToLoadProductsPleaseContactAnAdministrator"]}\n- ${e.message} (@/${(e.span?.start.line ?? -2) + 1}:${(e.span?.start.column ?? -2) + 1})",
      true,
    );
  } catch (e) {
    await AnsiControl.fullscreenBufferEnd(
      console,
      "${l10n["failedToLoadProductsPleaseContactAnAdministrator"]}\n- ${e.toString()}",
      true,
    );
  }

  final headerPngFile = File(
    Directory.current.uri
        .resolve(Products.instance.brand.images.header)
        .toFilePath(),
  );
  final footerJpegFile = File(
    Directory.current.uri
        .resolve(Products.instance.brand.images.footer)
        .toFilePath(),
  );

  Uint8List? headerPng;
  Uint8List? footerJpeg;
  try {
    if (await headerPngFile.exists()) {
      headerPng = await headerPngFile.readAsBytes();
    }
    if (await footerJpegFile.exists()) {
      footerJpeg = await footerJpegFile.readAsBytes();
    }
  } catch (_) {}

  String? headerAscii;
  String? footerAscii;
  try {
    final asciiArtConverterHeader = AsciiArtConverter(
      width: Products.instance.brand.formatImageHeaderWidth(12),
      charset: CharSet.shadedBlocks,
    );
    final asciiArtConverterFooter = asciiArtConverterHeader.copyWith(
      width: Products.instance.brand.formatImageFooterWidth(12),
    );

    if (headerPng != null) {
      headerAscii = await asciiArtConverterHeader.convert(headerPng);
    }
    if (footerJpeg != null) {
      footerAscii = await asciiArtConverterFooter.convert(footerJpeg);
    }
  } catch (_) {}

  var serial = math.max(
    (await serialFile.exists())
        ? int.tryParse(await serialFile.readAsString()) ?? 0
        : 0,
    0,
  );

  final pdfTheme = pw.ThemeData.withFont(
    base: pw.Font.ttf(
      ByteData.view(
        (await File(
          "assets/fonts/CourierPrime-Regular.ttf",
        ).readAsBytes()).buffer,
      ),
    ),
    bold: pw.Font.ttf(
      ByteData.view(
        (await File("assets/fonts/CourierPrime-Bold.ttf").readAsBytes()).buffer,
      ),
    ),
    italic: pw.Font.ttf(
      ByteData.view(
        (await File(
          "assets/fonts/CourierPrime-Italic.ttf",
        ).readAsBytes()).buffer,
      ),
    ),
    boldItalic: pw.Font.ttf(
      ByteData.view(
        (await File(
          "assets/fonts/CourierPrime-BoldItalic.ttf",
        ).readAsBytes()).buffer,
      ),
    ),
  );

  Map<Product, int>? lastIterationProductsReset;
  DateTime? lastIterationIssueTime;

  while (true) {
    AnsiControl.clearScreen(console);
    console.writeLine(
      // ASCII font 'Speed' by Claude Martins (1995) on FIGlet
      "${(AnsiEscape.bold & AnsiEscape.yellow).format(r"""
   ______  _______                                                 _____      _______________________
   ___   |/  /__(_)____________________________________________ ______(_)________  __ \_  __ \_  ___/
   __  /|_/ /__  /_  ___/_  ___/  __ \  ___/  __ \_  ___/_  __ `__ \_  /_  ___/_  /_/ /  / / /____ \ 
   _  /  / / _  / / /__ _  /   / /_/ / /__ / /_/ /(__  )_  / / / / /  / / /__ _  ____// /_/ /____/ / 
   /_/  /_/  /_/  \___/ /_/    \____/\___/ \____//____/ /_/ /_/ /_//_/  \___/ /_/     \____/ /____/  """)}\n",
    );

    var issueTime = lastIterationIssueTime;
    final selected = ProductInput(
      message: l10n["selectProducts"],
      options: Products.instance.products,
      defaultValues: lastIterationProductsReset ?? {},
      config: config,
      onCtrlC: () => exitState = true,
      serial: () => (serial + 1).toString(),
      issue: (edit) {
        if (edit) issueTime ??= DateTime.now();
        return issueTime != null
            ? DateFormat.yMd(
                l10n.locale,
              ).toPadded().add_Hms().format(issueTime!)
            : null;
      },
      issueMidnight: () {
        if (issueTime == null) return null;
        return DateFormat.yMd(l10n.locale).toPadded().add_Hms().format(
          DateTime(issueTime!.year, issueTime!.month, issueTime!.day, 0, 0, 0),
        );
      },
      headerAscii:
          headerAscii
              ?.split("\n")
              .map(
                (e) => e.substring(
                  0,
                  math.min(
                    e.length,
                    Products.instance.brand.formatImageHeaderWidth(12),
                  ),
                ),
              )
              .toList()
            ?..removeWhere((e) => e.trim().isEmpty),
      footerAscii:
          footerAscii
              ?.split("\n")
              .map(
                (e) => e.substring(
                  0,
                  math.min(
                    e.length,
                    Products.instance.brand.formatImageFooterWidth(12),
                  ),
                ),
              )
              .toList()
            ?..removeWhere((e) => e.trim().isEmpty),
    ).selectSync(console);
    if (exitState) await AnsiControl.fullscreenBufferEnd(console);
    if (selected == null) {
      TerminalBox.contents.write(
        console,
        widthLong,
        "$inform ${l10n["selectionCancelled"]}",
        2 + l10n["selectionCancelled"].length,
      );
      AnsiControl.cursorNewLine(console);
      await enterToContinue(console);
      continue;
    }

    lastIterationProductsReset = null;
    lastIterationIssueTime = null;

    if (selected.isEmpty && !config.get("allowEmptySelection", false)) {
      TerminalBox.contents.write(
        console,
        widthLong,
        "$exclaim ${l10n["noProductsSelected"]}",
        2 + l10n["noProductsSelected"].length,
      );
      AnsiControl.cursorNewLine(console);
      await enterToContinue(console);
      continue;
    }
    if (selected.values.any((e) => e >= 20) &&
        !ConfirmationInput(
          message: l10n["unusuallyLargeNumber"],
          fallback: false,
          onCtrlC: () => exitState = true,
        ).selectSync(console)) {
      if (exitState) await AnsiControl.fullscreenBufferEnd(console);
      lastIterationProductsReset = selected;
      lastIterationIssueTime = issueTime;
      continue;
    }
    if (!ConfirmationInput(
      message: l10n["confirmSelection"],
      fallback: true,
      onCtrlC: () => exitState = true,
    ).selectSync(console)) {
      if (exitState) await AnsiControl.fullscreenBufferEnd(console);
      lastIterationProductsReset = selected;
      lastIterationIssueTime = issueTime;
      continue;
    }

    AnsiControl.cursorNewLine(console);

    TerminalBox.contents.write(
      console,
      widthLong,
      "$inform ${l10n["generatingContent"]}",
      2 + l10n["generatingContent"].length,
    );
    AnsiControl.setProgress(console, AnsiControl.progressStateIndeterminate, 0);
    serial += 1;
    serialFile.writeAsStringSync(serial.toString());

    final pdf = generatePrimaryPdf(
      selected: selected,
      theme: pdfTheme,
      config: config,
      headerPng: headerPng,
      footerJpeg: footerJpeg,
      serial: serial,
      issueTime: issueTime!,
    );
    await resultFile.writeAsBytes(await pdf.save());

    final tax = Tax.calculateTax(selected);
    final currency =
        tax.product.values.firstOrNull?.currency ??
        tax.total.values.firstOrNull?.currency ??
        defaultCurrency;
    await transactionStore.transactions.insertOnConflictUpdate(
      TransactionsCompanion.insert(
        id: Value(serial),
        timestamp: issueTime!.microsecondsSinceEpoch,
        data: {
          "meta": {
            "startTime": issueTime!.millisecondsSinceEpoch,
            "issueTime": DateTime.now().millisecondsSinceEpoch,
          },
          "selected": selected.map((k, v) => MapEntry(k.id, v)),
          "products": selected.keys.map((p) => p.toJson()).toList(),
          "total": {
            "currency": currency.code,
            "entries": selected.entries
                .map(
                  (e) => ((e.key.price ?? Cash(0, currency)) * e.value).value,
                )
                .toList(),
            "tax": {
              ...tax.product.map((t, c) => MapEntry(t.name, c.value)),
              ...tax.total.map((t, c) => MapEntry(t.name, c.value)),
            },
            "amountNoTax": selected.entries
                .map((e) => (e.key.price ?? Cash(0, currency)) * e.value)
                .reduce((a, b) => a + b)
                .value,
            "amount": () {
              final tmp =
                  selected.entries
                      .map((e) => (e.key.price ?? Cash(0, currency)) * e.value)
                      .reduce((a, b) => a + b) +
                  tax.product.entries.fold(
                    Cash(0, currency),
                    (p, e) => p + e.value,
                  ) +
                  tax.total.entries.fold(
                    Cash(0, currency),
                    (p, e) => p + e.value,
                  );
              return tmp.value;
            }(),
          },
        },
        receipt: await resultFile.readAsBytes(),
      ),
    );

    if (config.get("skipPrinting", false)) {
      AnsiControl.cursorNewLine(console);
      TerminalBox.contents.write(
        console,
        widthLong,
        "$inform ${l10n["generationSuccessful"]} ${l10n["printingSkippedDueToConfiguration"]}",
        2 +
            l10n["generationSuccessful"].length +
            1 +
            l10n["printingSkippedDueToConfiguration"].length,
      );
      AnsiControl.cursorNewLine(console);
      AnsiControl.setProgress(console, AnsiControl.progressStateNone, 0);
      await enterToContinue(console);
      continue;
    }
    AnsiControl.cursorNewLine(console);
    TerminalBox.contents.write(
      console,
      widthLong,
      "$inform ${l10n["generationSuccessful"]} ${l10n["printing"]}",
      2 + l10n["generationSuccessful"].length + 1 + l10n["printing"].length,
    );

    ProcessResult? printer;
    try {
      printer = await Process.run("lpr", [
        "-H",
        config.get("host", "localhost:631"),
        "-P",
        config.get("printer", "TM-T88V"),
        "-o",
        "media=RP${config.get("pageWidth", 7.22) * 10}x2000",
        "-T",
        "Receipt",
        resultFile.path,
      ]);
    } catch (_) {}
    if (printer?.exitCode != 0) {
      AnsiControl.setProgress(console, AnsiControl.progressStateNone, 0);
      AnsiControl.clearScreen(console);
      console
        ..writeErrorLine(
          "$exclaim ${l10n["printingFailed"]} ${AnsiEscape.faint.format("(${l10n["exitedWith"]} ${printer?.exitCode ?? "unknown"})")}",
        )
        ..writeErrorLine(AnsiEscape.faint.format("-----"))
        ..writeErrorLine(
          ((printer?.stdout is! String || printer?.stdout.isNotEmpty)
                  ? printer?.stdout
                  : null) ??
              AnsiEscape.italic.format("No output"),
        )
        ..writeErrorLine(AnsiEscape.faint.format("-----"))
        ..writeErrorLine(
          ((printer?.stderr is! String || printer?.stderr.isNotEmpty)
                  ? printer?.stderr
                  : null) ??
              AnsiEscape.italic.format("No error output"),
        )
        ..writeErrorLine(AnsiEscape.faint.format("-----"));
      await enterToContinue(console, true, false);
      continue;
    }

    await resultFile.delete();
    AnsiControl.cursorNewLine(console);
    TerminalBox.contents.write(
      console,
      widthLong,
      "$inform ${l10n["printingSuccessful"]}",
      2 + l10n["printingSuccessful"].length,
    );
    AnsiControl.cursorNewLine(console);
    AnsiControl.setProgress(console, AnsiControl.progressStateNone, 0);
    await enterToContinue(console);
  }
}
