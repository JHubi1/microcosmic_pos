import 'package:dart_console/dart_console.dart';

import '../utils/ansi.dart';
import '../utils/l10n.dart';
import 'widgets.dart';

class ConfirmationInput {
  final String message;
  final bool? fallback;
  final bool respectCtrlC;

  ConfirmationInput({
    required this.message,
    this.fallback,
    this.respectCtrlC = true,
  });

  bool selectSync(Console console) {
    final l10n = L10n.instance;

    if (!console.hasTerminal) {
      final selectionPart = fallback == null
          ? "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"]}"
          : fallback!
          ? "${l10n["confirmationOptionYes"].toUpperCase()}/${l10n["confirmationOptionNo"]}"
          : "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"].toUpperCase()}";
      console.write(
        "$ask ${message.replaceAll("\n", " ")} ${AnsiEscape.faint.format("($selectionPart)")}: ${AnsiEscape.yellow.format("${l10n["confirmationNoTerminalDetectedUsingFallback"]} '${(fallback ?? false) ? l10n["confirmationOptionYesLong"] : l10n["confirmationOptionNoLong"]}'.")}",
      );
      AnsiControl.cursorNewLine(console);
      return fallback ?? false;
    }

    Coordinate? startingAt;
    String? lastLine;
    var input = "";

    bool? evaluateInput() {
      final trimmed = input.trim().toLowerCase();
      if (trimmed.isEmpty && fallback != null) {
        return fallback;
      } else if (l10n["confirmationOptionYesVariants"]
          .split(",")
          .contains(trimmed)) {
        return true;
      } else if (l10n["confirmationOptionNoVariants"]
          .split(",")
          .contains(trimmed)) {
        return false;
      }
      return null;
    }

    void drawScreen() {
      console.hideCursor();

      if (startingAt == null) {
        final selectionPart = fallback == null
            ? "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"]}"
            : fallback!
            ? "${l10n["confirmationOptionYes"].toUpperCase()}/${l10n["confirmationOptionNo"]}"
            : "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"].toUpperCase()}";
        final message =
            "$ask ${this.message.replaceAll("\n", " ")} ${AnsiEscape.faint.format("($selectionPart)")}: ";

        startingAt = Coordinate(
          console.cursorPosition!.row,
          console.cursorPosition!.col +
              2 +
              2 +
              this.message.replaceAll("\n", " ").length +
              2 +
              selectionPart.length +
              3,
        );

        console.write(
          TerminalBox.contents.formatLine(
            (console.windowWidth / 2).ceil(),
            message,
          ),
        );
      }

      console
        ..cursorPosition = startingAt
        ..write(" " * (lastLine?.length ?? 0))
        ..cursorPosition = startingAt;

      lastLine = input;
      var text = input;
      if (evaluateInput() == null) {
        text = AnsiEscape.red.format(text);
      }
      console
        ..write(text)
        ..showCursor();
    }

    while (true) {
      drawScreen();
      final pressedKey = console.readKey();

      final selectionPart = fallback == null
          ? "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"]}"
          : fallback!
          ? "${l10n["confirmationOptionYes"].toUpperCase()}/${l10n["confirmationOptionNo"]}"
          : "${l10n["confirmationOptionYes"]}/${l10n["confirmationOptionNo"].toUpperCase()}";
      final inputMathLength =
          (console.windowWidth / 2).ceil() -
          (2 +
              2 +
              message.replaceAll("\n", " ").length +
              2 +
              selectionPart.length +
              3 +
              2);
      final inputLengthRemaining = inputMathLength - input.length;

      if (pressedKey.isControl) {
        switch (pressedKey.controlChar) {
          case ControlCharacter.ctrlC when respectCtrlC:
            AnsiControl.fullscreenBufferEnd(console);
          case ControlCharacter.enter:
            final result = evaluateInput();
            console.writeLine();
            if (result != null) {
              return result;
            }
          case ControlCharacter.backspace:
            if (input.isNotEmpty) {
              input = input.substring(0, input.length - 1);
            }
          case ControlCharacter.delete:
            input = "";
          case ControlCharacter.escape:
            console.writeLine();
            return fallback ?? false;
          default:
        }
      } else {
        final char = pressedKey.char;
        if (RegExp(r"[a-zA-Z]").hasMatch(char) && inputLengthRemaining > 0) {
          input += char;
        }
      }
    }
  }
}
