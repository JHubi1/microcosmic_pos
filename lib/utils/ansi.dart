import 'dart:async';
import 'dart:io';

import 'package:dart_console/dart_console.dart';

import '../transaction_store/transaction_store.dart';
import 'l10n.dart';

class AnsiEscape {
  final List<int> _value = [];
  String get _generated {
    if (_value.isEmpty) return "\x1B[0m";
    return "\x1B[${_value.join(";")}m";
  }

  @override
  String toString() => _generated;
  String format(String text) => "$_generated$text$reset";

  AnsiEscape(Object value) {
    if (value is int) {
      _value.add(value);
    } else if (value is List<int>) {
      _value.addAll(value);
    } else {
      throw UnimplementedError("Invalid value type ${value.runtimeType}");
    }
  }

  static AnsiEscape get reset => AnsiEscape(0);
  static AnsiEscape get bold => AnsiEscape(1);
  static AnsiEscape get faint => AnsiEscape(2);
  static AnsiEscape get italic => AnsiEscape(3);
  static AnsiEscape get underline => AnsiEscape(4);
  static AnsiEscape get inverse => AnsiEscape(7);

  static AnsiEscape get black => AnsiEscape(90);
  static AnsiEscape get red => AnsiEscape(91);
  static AnsiEscape get green => AnsiEscape(92);
  static AnsiEscape get yellow => AnsiEscape(93);
  static AnsiEscape get blue => AnsiEscape(94);
  static AnsiEscape get magenta => AnsiEscape(95);
  static AnsiEscape get cyan => AnsiEscape(96);
  static AnsiEscape get white => AnsiEscape(97);

  AnsiEscape get colorIsBackground =>
      AnsiEscape(_value.map((e) => e + 10).toList());
  AnsiEscape get colorIsForeground =>
      AnsiEscape(_value.map((e) => e - 10).toList());

  AnsiEscape operator &(AnsiEscape other) =>
      AnsiEscape([..._value, ...other._value]);

  static RegExp get regex => RegExp(r"(\x9B|\x1B\[)[0-?]*[ -\/]*[@-~]");
}

class AnsiControl {
  static void cursorNewLine(Console console) => console
    ..cursorDown()
    ..cursorPosition = Coordinate(console.cursorPosition!.row, 0);
  static void clearScreen(Console console) =>
      console.write("\x1B[2J\x1B[3J\x1B[H");
  static void setTitle(Console console, String title) =>
      console.write("\x1B]0;$title\x07");

  static void fullscreenBufferStart(Console console) =>
      console.write("\x1B[?1049h");

  static Future<Never> fullscreenBufferEnd(
    Console console, [
    String? message,
    bool? messageIsError,
  ]) async {
    final l10n = message == null ? L10n.instance : null;
    console.write("\x1B[?1049l");

    if (message != null && messageIsError == true) {
      ((messageIsError == true) ? console.writeErrorLine : console.writeLine)
          .call(AnsiEscape.red.format(message));
      return exit(1);
    }

    console
      ..writeLine(
        message != null
            ? AnsiEscape.yellow.format(message)
            : AnsiEscape.italic.format(l10n!["exitingMicrocosmicPOSGoodbye"]),
      )
      ..showCursor();

    await transactionStore.safeExit();
    return exit(0);
  }

  static void setProgress(Console console, int state, double progress) {
    assert(progress >= 0 && progress <= 1, "Progress must be between 0 and 1");
    console.write("\x1B]9;4;$state;${(progress * 100).toInt()}\x07");
  }

  static int progressStateNone = 0;
  static int progressStateNormal = 1;
  static int progressStateError = 2;
  static int progressStateIndeterminate = 3;
  static int progressStateWarning = 4;
}
