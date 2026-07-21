import 'dart:math' as math;

import 'package:dart_console/dart_console.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../products.dart';
import '../utils/ansi.dart';
import '../utils/config.dart';
import '../utils/l10n.dart';
import 'widgets.dart';

typedef LastLinesStore = ({
  List<String> lastLines,
  List<String> lastPreviewLines,
});

String _defaultDisplay(dynamic option) => option.toString();
double? _defaultPrice(_, _) => null;

class ProductInput<T extends Object?, V extends num> {
  final String message;
  final List<T> options;
  final Map<String, Object?> config;
  final Map<T, V> defaultValues;
  final String Function(T option) display;
  final double? Function(T option, V value) price;
  final List<T> Function(String query)? search;
  final bool respectCtrlC;

  final void Function(LastLinesStore lastLines) storeLastLines;
  final LastLinesStore? Function() getLastLines;

  final String Function() serial;
  final String? Function(bool edit) issue;

  final List<String>? headerAscii;
  final List<String>? footerAscii;

  ProductInput({
    required this.message,
    required this.options,
    this.defaultValues = const {},
    required this.config,
    this.display = _defaultDisplay,
    this.price = _defaultPrice,
    this.search,
    this.respectCtrlC = true,
    required this.storeLastLines,
    required this.getLastLines,
    required this.serial,
    required this.issue,
    required this.headerAscii,
    required this.footerAscii,
  });

  Map<T, V>? selectSync(Console console) {
    final l10n = L10n.instance;

    final startingAt = console.cursorPosition;
    final state = Map<T, V>.of(defaultValues);

    final lastLinesStore = getLastLines.call();

    var lastLines = lastLinesStore?.lastLines ?? [];
    var lastPreviewLines = lastLinesStore?.lastPreviewLines ?? [];
    var previousValue = "";
    var currentInput = "";

    var errorAtPointer = false;
    var pointer = 0;
    if (state[options[pointer]] != null) {
      currentInput = state[options[pointer]]!.toString();
      previousValue = currentInput;
    }

    final searchable = search != null;
    var searching = false;
    var searchQuery = "";

    final scrollOffset = 0;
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

      final converter = () {
        if (V == int || V == num) {
          return (String input) => int.tryParse(input) as V?;
        } else if (V == double) {
          return (String input) => double.tryParse(input) as V?;
        } else {
          throw Exception("Unsupported type $V");
        }
      }();
      final parsed = converter(currentInput);
      if (parsed != null) {
        state[options[pointer]] = parsed;
        errorAtPointer = false;
      } else {
        errorAtPointer = true;
      }
    }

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

      final availableOptions = search != null
          ? search!.call(searchQuery)
          : options;

      final lineCount =
          math.max(availableOptions.length, 1) +
          2 + // Session info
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
            lines.add(
              TerminalBox.contents.formatLine(
                widthLong,
                "$inform ${AnsiEscape.italic.format("${l10n["serialNumber"].padRight(16 - 2)}${serial.call()}")}",
              ),
            );
          case 2:
            lines.add(
              TerminalBox.contents.formatLine(
                widthLong,
                "$inform ${AnsiEscape.italic.format("${l10n["issue"].padRight(16 - 2)}${issue.call(false) ?? l10n["notAvailable"]}")}",
              ),
            );
          case 3:
            lines.add(TerminalBox.separator.formatLine(widthLong));
          case 4:
            final message = this.message.replaceAll("\n", " ");
            final line = "$ask $message";

            final searchMaxLength = widthLong - (4 + message.length + 4 + 2);

            final query = searchQuery.substring(
              searchQuery.length -
                  (math.min(searchQuery.length, searchMaxLength)),
            );
            final search =
                ((searching
                            ? AnsiEscape.reset
                            : (searchQuery.isEmpty
                                  ? AnsiEscape.faint
                                  : AnsiEscape.white)) &
                        AnsiEscape.underline)
                    .format(query.padRight(12));
            searchingOffsetX = 4 + message.length + 4 + query.length;

            lines.add(
              TerminalBox.contents.formatLine(
                widthLong,
                "$line  ${query.length == searchQuery.length ? AnsiEscape.faint.format("\u276F") : (searching ? AnsiEscape.inverse : AnsiEscape.reset).format("<")} $search",
              ),
            );
          default:
            if (availableOptions.isEmpty ||
                i - offsetY - scrollOffset >= availableOptions.length) {
              if (availableOptions.isEmpty &&
                  i - offsetY - scrollOffset == availableOptions.length) {
                lines.add(
                  TerminalBox.contents.formatLine(
                    widthLong,
                    "  ${AnsiEscape.faint.format("[  ]")} ${AnsiEscape.italic.format(l10n["noResults"])}",
                  ),
                );
              } else if (i == console.windowHeight - startingAt.row - 1) {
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

            final option = availableOptions[i - offsetY - scrollOffset];
            final isSelected = pointer == i - offsetY - scrollOffset;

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

            final price = this.price.call(option, (V == double ? 1.0 : 1) as V);
            var priceString = price != null
                ? "   ${NumberFormat.simpleCurrency(locale: l10n.locale, name: config.get("currency", "EUR")).format(price)}"
                : null;

            final nameMaxLength =
                widthLong -
                (4 + 3 + magnitude + (priceString?.length ?? 0) + 2);
            final name = display
                .call(option)
                .replaceAll("\n", " ")
                .substring(
                  0,
                  math.min(display.call(option).length, nameMaxLength),
                )
                .padRight(nameMaxLength);

            if ((!isSelected || searching) && priceString != null) {
              priceString = AnsiEscape.faint.format(priceString);
            }

            final seeMoreOrSpace = scrollOffsetMax > 0
                ? (i + startingAt.row == console.windowHeight - 2
                      ? "\u2304"
                      : " ")
                : " ";

            lines.add(
              TerminalBox.contents.formatLine(
                widthLong,
                "$seeMoreOrSpace $bracketLeft$value$bracketRight $name${priceString ?? ""}",
              ),
            );
        }
      }

      String previewContent(
        String text, {
        bool italic = true,
        bool center = true,
        bool right = false,
      }) {
        var content = text;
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

      final previewPriceTotal = state.entries
          .map((e) => price.call(e.key, e.value) ?? 0)
          .fold<double>(0, (a, b) => a + b);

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
          final text1 =
              "${NumberFormat.decimalPattern(l10n.locale).format(e.value).padLeft(magnitudeFormatted)}\u00D7 ${display.call(e.key).toUpperCase()}";
          final text2 = price.call(e.key, e.value) != null
              ? "  ${NumberFormat.simpleCurrency(locale: l10n.locale, name: config.get("currency", "EUR")).format(price.call(e.key, e.value)!).split("\u00A0").first}"
              : null;

          final text1MaxLength =
              (widthShort - 4) ~/ 2 - 4 - (text2?.length ?? 0);

          return previewContent(
            text1
                    .substring(0, math.min(text1.length, text1MaxLength))
                    .padRight(text1MaxLength) +
                (text2 ?? ""),
            italic: false,
            center: false,
          );
        }),
        if (state.entries.isNotEmpty &&
            (previewPriceTotal > 0 || config.get("totalOnNoPrice", false))) ...[
          previewContent("-" * 7, italic: false, right: true),
          // previewContent(""),
          previewContent(
            () {
              final text1 =
                  "${l10n["totalIn"]} ${config.get("currency", "EUR")}";
              final text2 =
                  "  ${NumberFormat.simpleCurrency(locale: l10n.locale, name: config.get("currency", "EUR")).format(previewPriceTotal).split("\u00A0").first}";

              final text1MaxLength = (widthShort - 4) ~/ 2 - 4 - text2.length;

              return text1
                      .substring(0, math.min(text1.length, text1MaxLength))
                      .padRight(text1MaxLength) +
                  text2;
            }(),
            italic: false,
            right: true,
          ),
          // previewContent(
          //   "${NumberFormat.decimalPattern(l10n.locale).format(state.values.fold(0, (a, b) => (a + b).toInt()))} ${l10n["itemCount"]}",
          //   italic: false,
          //   center: false,
          // ),
        ],
        if (footerAscii != null) ...[
          previewContent(""),
          ...footerAscii!.map(previewContent),
        ],
        if (Products.instance.brand.footerLine != null) ...[
          previewContent(""),
          ...Products.instance.brand.formatFooterLine()!.map(previewContent),
        ],
        previewContent(""),
        previewContent("${l10n["serialNumber"]} ${serial.call()}"),
        if (config.get("issueDateTime", true))
          previewContent(
            "${l10n["issue"]} ${issue.call(false) ?? l10n["notAvailable"]}",
          ),
        previewContent(""),
        TerminalBox.contents.voidLeft.formatLine(
          widthShort,
          TerminalBox.bottomSquare
              .formatLine((widthShort - 4) ~/ 2, null, AnsiEscape.faint)
              .alignText(width: widthShort, alignment: TextAlignment.center),
        ),
        TerminalBox.contents.voidLeft.formatLine(widthShort),
      ];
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
                ("\u2304 " * ((((widthShort - 4) / 2).round() - 2) ~/ 2))
                    .trim()
                    .alignText(
                      width: widthShort,
                      alignment: TextAlignment.center,
                    ),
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

      for (var i = 0; i < lines.length; i++) {
        if (lines[i] != lastLines.elementAtOrNull(i) ||
            preview[i] != lastPreviewLines.elementAtOrNull(i)) {
          console
            ..cursorPosition = Coordinate(startingAt.row + i, startingAt.col)
            ..eraseCursorToEnd()
            ..write(lines[i] + preview[i]);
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
                startingAt.row + pointer + offsetY,
                startingAt.col + 5 + magnitude,
              )
        ..showCursor();
    }

    while (true) {
      drawScreen();
      final pressedKey = console.readKey();

      final availableOptions = search != null
          ? search!.call(searchQuery)
          : options;

      if (pressedKey.isControl) {
        switch (pressedKey.controlChar) {
          case ControlCharacter.ctrlC when respectCtrlC:
            console.cursorPosition = Coordinate(
              startingAt!.row + availableOptions.length + offsetY,
              startingAt.col,
            );
            AnsiControl.fullscreenBufferEnd(console);
          case ControlCharacter.enter when !errorAtPointer:
            pointer = -1;
            errorAtPointer = false;
            searching = false;
            currentInput = "";
            drawScreen(isFinal: true);
            console.cursorPosition = Coordinate(
              startingAt!.row + availableOptions.length + offsetY,
              startingAt.col,
            );
            storeLastLines.call((
              lastLines: lastLines,
              lastPreviewLines: lastPreviewLines,
            ));
            return state;
          case ControlCharacter.home:
            pointer = -1;
            errorAtPointer = false;
            searching = false;
            currentInput = "";
            drawScreen(isFinal: true);
            console.cursorPosition = Coordinate(
              startingAt!.row + availableOptions.length + offsetY,
              startingAt.col,
            );
            storeLastLines.call((
              lastLines: lastLines,
              lastPreviewLines: lastPreviewLines,
            ));
            return null;
          case ControlCharacter.arrowUp || ControlCharacter.arrowLeft
              when availableOptions.isNotEmpty:
            if (searching) {
              searching = false;
              pointer = availableOptions.length - 1;
            } else {
              pointer = (pointer - 1) % availableOptions.length;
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
          case ControlCharacter.ctrlF when searchable:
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
        if (RegExp(r"[a-zA-Z]").hasMatch(char) && searchable) {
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
          } else if (char == "." &&
              !currentInput.contains(".") &&
              V == double) {
            currentInput += char;
          }
          searching = false;
          storeCurrentInputIfValid();
        }
      }
    }
  }
}
