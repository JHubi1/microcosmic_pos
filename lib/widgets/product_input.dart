import 'dart:math' as math;

import 'package:dart_console/dart_console.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../products.dart';
import '../utils/ansi.dart';
import '../utils/config.dart';
import '../utils/currency.dart';
import '../utils/l10n.dart';
import '../version.dart';
import 'widgets.dart';

class ProductInput {
  final String message;
  final List<Product> options;
  final Map<String, Object?> config;
  final Map<Product, int> defaultValues;
  final void Function() onCtrlC;

  final String Function() serial;
  final String? Function(bool edit) issue;
  final String? Function() issueMidnight;

  final List<String>? headerAscii;
  final List<String>? footerAscii;

  ProductInput({
    required this.message,
    required this.options,
    this.defaultValues = const {},
    required this.config,
    required this.onCtrlC,
    required this.serial,
    required this.issue,
    required this.issueMidnight,
    required this.headerAscii,
    required this.footerAscii,
  });

  Map<Product, int>? selectSync(Console console) {
    final l10n = L10n.instance;

    final startingAt = console.cursorPosition;
    final state = Map<Product, int>.from(defaultValues);

    var lastLines = [];
    var lastPreviewLines = [];
    var previousValue = "";
    var currentInput = "";

    var errorAtPointer = false;
    var pointer = 0;
    if (state[options[pointer]] != null) {
      currentInput = state[options[pointer]]!.toString();
      previousValue = currentInput;
    }

    List<Product> search(String query) {
      if (query.isEmpty) return options;
      return Products.instance.products.where((p) {
        final search = query.toLowerCase();
        final searchHints = p.searchHint
            ?.split(",")
            .map((e) => e.trim().toLowerCase())
            .toList();
        return p.id.toLowerCase().contains(search) ||
            (p.format().toLowerCase().contains(search)) ||
            (searchHints?.any((e) => e.contains(search)) ?? false);
      }).toList();
    }

    var searching = false;
    var searchQuery = "";

    var scrollOffset = 0;
    var scrollOffsetMax = 0;

    var previewScrollOffset = 0;
    var previewScrollOffsetMax = 0;

    // easier layout
    var offsetY = 0;
    var searchingOffsetX = 0;

    void storeCurrentInputIfValid() {
      if (currentInput.isEmpty) {
        state.remove(options[pointer]);
        errorAtPointer = false;
        return;
      }

      final parsed = int.tryParse(currentInput);
      if (parsed != null) {
        state[options[pointer]] = parsed;
        errorAtPointer = false;
      } else {
        errorAtPointer = true;
      }
    }

    // MARK: Draw Screen
    void drawScreen({bool isFinal = false, bool redrawOnRedrawLock = false}) {
      console
        ..hideCursor()
        ..cursorPosition = startingAt;

      final width = console.windowWidth / 2;
      final widthLong = width.ceil();
      final widthShort = width.floor();

      var magnitude = math.max(2, currentInput.length);
      for (var value in state.values) {
        magnitude = math.max(magnitude, value.toString().length);
      }

      var magnitudeFormatted = math.max(2, magnitude);
      for (var value in state.values) {
        magnitudeFormatted = math.max(
          magnitudeFormatted,
          NumberFormat.decimalPattern(l10n.locale).format(value).length,
        );
      }

      final sessionInfo = <String, String>{
        l10n["appVersion"]: appVersion,
        l10n["issue"]: issue.call(false) ?? l10n["notAvailable"],
        l10n["transaction"]: serial.call(),
      };
      var sessionInfoIndent = 16;
      while (sessionInfo.entries.any(
        (e) => e.key.length > (sessionInfoIndent - 2),
      )) {
        sessionInfoIndent += 16;
      }

      var availableOptions = isFinal ? <Product>[] : null;
      availableOptions ??= search(searchQuery);

      final lineCount =
          math.max(availableOptions.length, 1) +
          sessionInfo.length +
          2 + // Padding
          1; // Message
      offsetY = lineCount - math.max(availableOptions.length, 1);

      scrollOffsetMax = math.max(
        availableOptions.length -
            (console.windowHeight - startingAt!.row - offsetY),
        0,
      );

      final lines = <String>[];

      for (var i = 0; i < (console.windowHeight - startingAt.row); i++) {
        switch (i) {
          case 0:
            lines.add(
              TerminalBox.topRounded.connectedRight.formatLine(
                widthLong,
                l10n["sessionInfo"],
              ),
            );
          case 1:
          case 2:
          case 3:
            lines.add(
              TerminalBox.contents.formatLine(
                widthLong,
                "$inform ${AnsiEscape.italic.format("${sessionInfo.entries.elementAt(i - 1).key.padRight(sessionInfoIndent - 2)}${sessionInfo.entries.elementAt(i - 1).value}")}",
              ),
            );
          case 4:
            lines.add(TerminalBox.separator.formatLine(widthLong));
          case 5:
            final message = this.message.replaceAll("\n", " ");
            final line = "$ask $message";

            final searchMaxLength = widthLong - (4 + message.length + 4 + 2);

            final query = searchQuery.substring(
              searchQuery.length -
                  (math.min(searchQuery.length, searchMaxLength)),
            );
            final searchInput =
                ((searching
                            ? AnsiEscape.reset
                            : (searchQuery.isEmpty
                                  ? AnsiEscape.faint
                                  : AnsiEscape.white)) &
                        AnsiEscape.underline)
                    .format(query.padRight(12));
            searchingOffsetX = 4 + message.length + 4 + query.length;

            final searchIndicator = query.length == searchQuery.length
                ? AnsiEscape.faint.format("\u276F")
                : (searching ? AnsiEscape.inverse : AnsiEscape.reset).format(
                    "<",
                  );

            final finalMessage =
                "${NumberFormat.decimalPattern(l10n.locale).format(state.length)} ${l10n[state.length == 1 ? "productSelected" : "productsSelected"]}";
            final search = true && !isFinal
                ? "  $searchIndicator $searchInput"
                : "  ${AnsiEscape.cyan.format(finalMessage.substring(0, math.min(finalMessage.length, searchMaxLength + 2)))}";

            lines.add(
              TerminalBox.contents.formatLine(widthLong, "$line$search"),
            );
          default:
            final isLast = i == console.windowHeight - startingAt.row - 1;

            if (availableOptions.isEmpty ||
                i - offsetY - scrollOffset >= availableOptions.length) {
              if (availableOptions.isEmpty &&
                  i - offsetY - scrollOffset == availableOptions.length &&
                  !isFinal) {
                lines.add(
                  TerminalBox.contents.formatLine(
                    widthLong,
                    "  ${AnsiEscape.faint.format("[  ]")} ${AnsiEscape.italic.format(l10n["noResults"])}",
                  ),
                );
              } else if (isLast) {
                var type = TerminalBox.bottomRounded;
                if (previewScrollOffset == previewScrollOffsetMax) {
                  type = type.connectedRight;
                }
                lines.add(type.formatLine(widthLong));
              } else {
                lines.add(TerminalBox.contents.formatLine(widthLong, ""));
              }
              continue;
            }

            final option = availableOptions[i - offsetY + scrollOffset];
            final isSelected = pointer == i - offsetY + scrollOffset;

            var bracketLeft = "[";
            var value =
                (isSelected ? currentInput : state[option]?.toString() ?? "")
                    .padLeft(magnitude);
            var bracketRight = "]";

            if (isSelected && !searching) {
              if (errorAtPointer) {
                bracketLeft = AnsiEscape.red.format("[");
                value = AnsiEscape.red.format(value);
                bracketRight = AnsiEscape.red.format("]");
              }
              bracketLeft = AnsiEscape.inverse.format(bracketLeft);
              value = AnsiEscape.inverse.format(value);
              bracketRight = AnsiEscape.inverse.format(bracketRight);
            } else {
              bracketLeft = AnsiEscape.faint.format(bracketLeft);
              value = AnsiEscape.cyan.format(value);
              bracketRight = AnsiEscape.faint.format(bracketRight);
            }

            final taxValue = Tax.calculateTax({option: 1}).product.entries.fold(
              Cash(0, defaultCurrency),
              (p, e) => p + e.value,
            );
            var priceString = option.price != null
                ? "   ${(option.price! + taxValue).format(withSymbol: true)}"
                : null;

            final nameMaxLength =
                widthLong -
                (4 + 3 + magnitude + (priceString?.length ?? 0) + 2);
            final name = option
                .format()
                .replaceAll("\n", " ")
                .substring(0, math.min(option.format().length, nameMaxLength))
                .padRight(nameMaxLength);

            if ((!isSelected || searching) && priceString != null) {
              priceString = AnsiEscape.faint.format(priceString);
            }

            // final seeMoreOrSpace = scrollOffsetMax > 0
            //     ? (i + startingAt.row == console.windowHeight - 1
            //           ? AnsiEscape.faint.format("\u21F5")
            //           : " ")
            //     : " ";

            final seeMoreOrSpace = scrollOffsetMax > 0
                ? (i + startingAt.row == console.windowHeight - 2
                      ? (pointer == 0 ? AnsiEscape.faint : AnsiEscape(<int>[]))
                            .format("\u2191")
                      : (i + startingAt.row == console.windowHeight - 1
                            ? (pointer == availableOptions.length - 1
                                      ? AnsiEscape.faint
                                      : AnsiEscape(<int>[]))
                                  .format("\u2193")
                            : " "))
                : " ";

            var box = TerminalBox.contents;
            if (isLast && previewScrollOffset == previewScrollOffsetMax) {
              box = box.connectedRight;
            }

            lines.add(
              box.formatLine(
                widthLong,
                "$seeMoreOrSpace $bracketLeft$value$bracketRight $name${priceString ?? ""}",
              ),
            );
        }
      }

      // MARK: Preview

      String previewContent(
        String text, {
        bool italic = true,
        bool center = true,
        bool right = false,
      }) {
        final contentSplit = text.split("\n");
        if (contentSplit.length > 1) {
          return contentSplit
              .map(
                (e) => previewContent(
                  e,
                  italic: italic,
                  center: center,
                  right: right,
                ),
              )
              .join("\n");
        }

        var content = contentSplit.first;
        if (italic && content.trim().isNotEmpty) {
          content = AnsiEscape.italic.format(content);
        }

        return TerminalBox.contents.voidLeft.formatLine(
          widthShort,
          TerminalBox.contents
              .formatLine(
                (widthShort - 4) ~/ 2,
                content.trim().isNotEmpty
                    ? content.alignText(
                        width: (widthShort - 4) ~/ 2 - 4,
                        alignment: right
                            ? TextAlignment.right
                            : (center
                                  ? TextAlignment.center
                                  : TextAlignment.left),
                      )
                    : null,
                AnsiEscape.faint,
              )
              .alignText(width: widthShort, alignment: TextAlignment.center),
        );
      }

      var previewHasPrice = state.entries.any((e) => e.key.price != null);
      final previewNewPriceTotal = state.entries
          .map(
            (e) => e.key.price != null
                ? e.key.price! * e.value
                : Cash(0, defaultCurrency),
          )
          .fold<Cash>(Cash(0, defaultCurrency), (a, b) => a + b);
      final previewTaxValue = Tax.calculateTax(state);
      previewHasPrice =
          previewHasPrice ||
          previewTaxValue.product.isNotEmpty ||
          previewTaxValue.total.isNotEmpty;
      final previewPriceTotal =
          previewNewPriceTotal +
          previewTaxValue.product.entries.fold<Cash>(
            Cash(0, defaultCurrency),
            (previousValue, element) => previousValue + element.value,
          ) +
          previewTaxValue.total.entries.fold<Cash>(
            Cash(0, defaultCurrency),
            (previousValue, element) => previousValue + element.value,
          );

      final previewIncludeSignature = state.entries.any(
        (e) => e.key.requireSignature,
      );

      final previewBuffer = <String>[
        TerminalBox.contents.voidLeft.formatLine(widthShort),
        TerminalBox.contents.voidLeft.formatLine(
          widthShort,
          TerminalBox.topSquare
              .formatLine((widthShort - 4) ~/ 2, null, AnsiEscape.faint)
              .alignText(width: widthShort, alignment: TextAlignment.center),
        ),
        previewContent(""),
        if (headerAscii != null) ...[
          ...headerAscii!.map(previewContent),
          previewContent(""),
        ],
        ...Products.instance.brand.formatHeaderLine().map(previewContent),
        previewContent(""),
        ...state.entries.map((e) {
          final price = e.key.price != null ? e.key.price! * e.value : null;

          final text1 =
              "${NumberFormat.decimalPattern(l10n.locale).format(e.value).padLeft(magnitudeFormatted)}\u00D7 ${e.key.format().toUpperCase()}";
          final text2 = price != null ? "  ${price.format()}" : null;

          final text1MaxLength =
              (widthShort - 4) ~/ 2 - 4 - (text2?.length ?? 0);
          final preview =
              text1
                  .substring(0, math.min(text1.length, text1MaxLength))
                  .padRight(text1MaxLength) +
              (text2 ?? "");

          final noteText = e.key.note;
          final noteTextFormatted = noteText
              ?.replaceFirst(RegExp(r"^\+"), "")
              .trim();
          final notePreview =
              noteTextFormatted != null && noteTextFormatted.isNotEmpty
              ? "\n${" " * magnitudeFormatted}  ${noteText!.startsWith("+") ? "+" : "|"} $noteTextFormatted"
                    .substring(
                      0,
                      math.min(
                        noteTextFormatted.length + magnitudeFormatted + 5,
                        text1MaxLength,
                      ),
                    )
              : "";

          return previewContent(
            preview + notePreview,
            italic: false,
            center: false,
          );
        }),
        if (previewTaxValue.product.isNotEmpty ||
            previewTaxValue.total.isNotEmpty) ...[
          previewContent("-" * 7, italic: false, right: true),
          previewContent(
            previewNewPriceTotal.format(),
            italic: false,
            right: true,
          ),
          ...previewTaxValue.product.entries.map((e) {
            final text1 = "${e.key.name} ${e.key.type()}";
            final text2 = "  + ${e.value.format()}";

            final text1MaxLength = (widthShort - 4) ~/ 2 - 4 - text2.length;

            return previewContent(
              text1
                      .substring(0, math.min(text1.length, text1MaxLength))
                      .padRight(text1MaxLength) +
                  text2,
              italic: false,
              right: true,
            );
          }),
          ...previewTaxValue.total.entries.map((e) {
            final text1 = "${e.key.name} ${e.key.type()} (${l10n["onTotal"]})";
            final text2 = "  ${e.value.format()}";

            final text1MaxLength = (widthShort - 4) ~/ 2 - 4 - text2.length;

            return previewContent(
              text1
                      .substring(0, math.min(text1.length, text1MaxLength))
                      .padRight(text1MaxLength) +
                  text2,
              italic: false,
              right: true,
            );
          }),
        ],
        if (state.entries.isNotEmpty &&
            (previewHasPrice || config.get("totalOnNoPrice", false))) ...[
          previewContent("-" * 7, italic: false, right: true),
          previewContent(
            () {
              final text1 =
                  "${l10n["totalIn"]} ${config.get("currency", "EUR")}";
              final text2 = "  ${previewPriceTotal.format()}";

              final text1MaxLength = (widthShort - 4) ~/ 2 - 4 - text2.length;

              return text1
                      .substring(0, math.min(text1.length, text1MaxLength))
                      .padRight(text1MaxLength) +
                  text2;
            }(),
            italic: false,
            right: true,
          ),
          previewContent(
            "${NumberFormat.decimalPattern(l10n.locale).format(state.values.fold(0, (a, b) => (a + b).toInt()))} ${l10n["itemCount"]}",
            italic: false,
            center: false,
          ),
        ],
        if (footerAscii != null) ...[
          previewContent(""),
          ...footerAscii!.map(previewContent),
        ],
        if (previewIncludeSignature) ...[
          previewContent(""),
          previewContent(""),
          previewContent(""),
          previewContent("_" * ((widthShort - 4) ~/ 2 - 4)),
          previewContent(
            AnsiEscape.italic.format(l10n["signature"]),
            italic: false,
            right: true,
          ),
        ],
        if (Products.instance.brand.footerLine != null) ...[
          previewContent(""),
          ...Products.instance.brand.formatFooterLine()!.map(previewContent),
        ],
        previewContent(""),
        previewContent("${l10n["transactionNumber"]} ${serial.call()}"),
        ...() {
          final issue = this.issue.call(false);
          final issueMidnight = issue != null
              ? this.issueMidnight.call()
              : null;
          return [
            previewContent("${l10n["start"]} ${issue ?? l10n["notAvailable"]}"),
            previewContent(
              "${l10n["issue"]} ${issueMidnight ?? l10n["notAvailable"]}",
            ),
          ];
        }(),
        previewContent(""),
        TerminalBox.contents.voidLeft.formatLine(
          widthShort,
          TerminalBox.bottomSquare
              .formatLine((widthShort - 4) ~/ 2, null, AnsiEscape.faint)
              .alignText(width: widthShort, alignment: TextAlignment.center),
        ),
        TerminalBox.contents.voidLeft.formatLine(widthShort),
      ].expand((p) => p.split("\n"));

      final preview = [
        TerminalBox.topRounded.voidLeft.formatLine(
          widthShort,
          l10n["receiptPreview"],
        ),
        ...previewBuffer
            .skip(previewScrollOffset)
            .take(console.windowHeight - startingAt.row - 2),
        if (previewBuffer.length - previewScrollOffset <
            console.windowHeight - startingAt.row - 2)
          ...List.generate(
            console.windowHeight -
                startingAt.row -
                2 -
                (previewBuffer.length - previewScrollOffset),
            (_) => TerminalBox.contents.voidLeft.formatLine(widthShort),
          ),
        previewScrollOffset == previewScrollOffsetMax
            ? TerminalBox.bottomRounded.voidLeft.formatLine(widthShort)
            : TerminalBox.contents.voidLeft.formatLine(
                widthShort,
                ("\u2193 " * ((((widthShort - 4) / 2).round() - 2) ~/ 2))
                    .trim()
                    .alignText(
                      width: widthShort,
                      alignment: TextAlignment.center,
                    ),
                null,
                AnsiEscape.faint,
              ),
      ];

      final previewScrollOffsetMaxTmp = previewScrollOffsetMax;
      final previewScrollOffsetTmp = previewScrollOffset;
      previewScrollOffsetMax = math.max(
        previewBuffer.length - (console.windowHeight - startingAt.row - 2),
        0,
      );
      previewScrollOffset = math.min(
        previewScrollOffset,
        previewScrollOffsetMaxTmp,
      );
      if ((previewScrollOffsetMax != previewScrollOffsetMaxTmp ||
              previewScrollOffset != previewScrollOffsetTmp) &&
          !redrawOnRedrawLock) {
        drawScreen(redrawOnRedrawLock: true);
        return;
      }

      final maxHeight = console.windowHeight - startingAt.row;
      if (!config.get("terminalBMode", false)) {
        for (var i = 0; i < math.min(lines.length, maxHeight); i++) {
          if (lines[i] != lastLines.elementAtOrNull(i) ||
              preview[i] != lastPreviewLines.elementAtOrNull(i)) {
            console
              ..cursorPosition = Coordinate(startingAt.row + i, startingAt.col)
              ..eraseCursorToEnd()
              ..write(lines[i] + preview[i]);
          }
        }
      } else {
        // File(
        //   "bMode.log",
        // ).writeAsStringSync("startingAt: $startingAt\n", mode: FileMode.append);
        for (var i = 0; i < math.min(lines.length, maxHeight); i++) {
          console
            ..cursorPosition = Coordinate(startingAt.row + i, startingAt.col)
            ..eraseCursorToEnd()
            ..write(lines[i] + preview[i])
          // ..cursorPosition = Coordinate(
          //   startingAt.row + i,
          //   console.windowWidth - 2,
          // )
          // ..write((i + 1).toString().padLeft(2))
          //
          ;
        }
      }
      lastLines = lines;
      lastPreviewLines = preview;

      console
        ..cursorPosition = searching
            ? Coordinate(
                startingAt.row + (offsetY - 1),
                startingAt.col + searchingOffsetX,
              )
            : Coordinate(
                startingAt.row + pointer + offsetY - scrollOffset,
                startingAt.col + 5 + magnitude,
              )
        ..showCursor();
    }

    // MARK: Main Loop

    while (true) {
      drawScreen();
      final pressedKey = console.readKey();
      final availableOptions = search(searchQuery);

      if (pressedKey.isControl) {
        switch (pressedKey.controlChar) {
          case ControlCharacter.ctrlC:
            console.cursorPosition = Coordinate(
              startingAt!.row + availableOptions.length + offsetY,
              startingAt.col,
            );
            onCtrlC.call();
            return null;
          case ControlCharacter.enter when !errorAtPointer:
            pointer = -1;
            errorAtPointer = false;
            searching = false;
            currentInput = "";
            drawScreen(isFinal: true);
            console.cursorPosition = Coordinate(
              startingAt!.row + offsetY,
              startingAt.col,
            );
            return state;
          case ControlCharacter.home:
            pointer = -1;
            errorAtPointer = false;
            searching = false;
            currentInput = "";
            drawScreen(isFinal: true);
            console.cursorPosition = Coordinate(
              startingAt!.row + offsetY,
              startingAt.col,
            );
            return null;
          case ControlCharacter.arrowUp || ControlCharacter.arrowLeft
              when availableOptions.isNotEmpty:
            if (searching) {
              searching = false;
              pointer = availableOptions.length - 1;
            } else {
              pointer = (pointer - 1) % availableOptions.length;
              scrollOffset = math.min(
                scrollOffsetMax,
                math.max(
                  0,
                  pointer - ((availableOptions.length - scrollOffsetMax) ~/ 2),
                ),
              );
              errorAtPointer = false;
            }

            currentInput = state[availableOptions[pointer]]?.toString() ?? "";
            previousValue = currentInput;
          case ControlCharacter.arrowDown ||
                  ControlCharacter.arrowRight ||
                  ControlCharacter.tab
              when availableOptions.isNotEmpty:
            if (searching) {
              searching = false;
              pointer = 0;
            } else {
              pointer = (pointer + 1) % availableOptions.length;
              scrollOffset = math.min(
                scrollOffsetMax,
                math.max(
                  0,
                  pointer - ((availableOptions.length - scrollOffsetMax) ~/ 2),
                ),
              );
              errorAtPointer = false;
            }

            currentInput = state[availableOptions[pointer]]?.toString() ?? "";
            previousValue = currentInput;
          case ControlCharacter.backspace:
            if (searching) {
              if (searchQuery.isNotEmpty) {
                searchQuery = searchQuery.substring(0, searchQuery.length - 1);
              }
            } else {
              if (currentInput.isNotEmpty) {
                currentInput = currentInput.substring(
                  0,
                  currentInput.length - 1,
                );
              }
              storeCurrentInputIfValid();
            }
          case ControlCharacter.delete:
            if (searching) {
              searchQuery = "";
            } else {
              currentInput = "";
              storeCurrentInputIfValid();
            }
          case ControlCharacter.escape:
            if (!searching) currentInput = previousValue;
          case ControlCharacter.ctrlF when true:
            if (searching) {
              searching = false;
              searchQuery = "";
            } else {
              searching = true;
            }
          case ControlCharacter.pageUp:
            previewScrollOffset = math.max(previewScrollOffset - 1, 0);
          case ControlCharacter.pageDown:
            previewScrollOffset = math.min(
              previewScrollOffset + 1,
              previewScrollOffsetMax,
            );
          default:
        }
      } else {
        final char = pressedKey.char;
        if (RegExp(r"[a-zA-Z]").hasMatch(char) && true) {
          searching = true;
          searchQuery += char.toLowerCase();
        } else {
          if (char == " ") {
            if (searching) {
              if (!searchQuery.endsWith(" ")) searchQuery += " ";
              continue;
            } else {
              currentInput = "1";
              issue.call(true);
            }
          } else if ((char == "0" && currentInput.isNotEmpty) ||
              RegExp(r"[1-9]").hasMatch(char)) {
            if (currentInput.length < 24) currentInput += char;
            issue.call(true);
          }
          searching = false;
          storeCurrentInputIfValid();
        }
      }
    }
  }
}
