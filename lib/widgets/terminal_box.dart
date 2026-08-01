import 'dart:math' as math;
import 'package:dart_console/dart_console.dart';

import '../utils/ansi.dart';

class TerminalBox {
  final String _start;
  final String _middle;
  final String _end;

  TerminalBox._(this._start, this._middle, this._end);

  static TerminalBox get topRounded =>
      TerminalBox._("\u256D", "\u2500", "\u256E");
  static TerminalBox get bottomRounded =>
      TerminalBox._("\u2570", "\u2500", "\u256F");
  static TerminalBox get topSquare =>
      TerminalBox._("\u250C", "\u2500", "\u2510");
  static TerminalBox get bottomSquare =>
      TerminalBox._("\u2514", "\u2500", "\u2518");
  static TerminalBox get separator =>
      TerminalBox._("\u251C", "\u2500", "\u2524");
  static TerminalBox get contents => TerminalBox._("\u2502", " ", "\u2502");

  TerminalBox get connectedLeft => TerminalBox._(
    switch (_start) {
      "\u256D" => "\u252C",
      "\u2570" => "\u2534",
      "\u251C" => "\u253C",
      "\u2502" => "\u2524",
      _ => _start,
    },
    _middle,
    _end,
  );
  TerminalBox get connectedRight =>
      TerminalBox._(_start, _middle, switch (_end) {
        "\u256E" => "\u252C",
        "\u256F" => "\u2534",
        "\u2524" => "\u253C",
        "\u2502" => "\u251C",
        _ => _end,
      });

  TerminalBox get voidLeft => TerminalBox._(_middle, _middle, _end);
  TerminalBox get voidRight => TerminalBox._(_start, _middle, _middle);

  String formatLine(
    int width, [
    String? content,
    AnsiEscape? boxStyle,
    AnsiEscape? contentStyle,
  ]) {
    var text = (content ?? "").replaceAll("\n", " ");
    final ansiWidth =
        text.length - text.replaceAll(AnsiEscape.regex, "").length;
    text = text.substring(0, math.min(width - 4 + ansiWidth, text.length));

    String padded;
    if (text.isNotEmpty) {
      padded = " $text ".padRight(width - 2 + ansiWidth, _middle);
    } else {
      padded = _middle * (width - 2);
    }

    if (contentStyle != null) {
      padded = contentStyle.format(padded);
    }

    var start = _start;
    var end = _end;
    if (boxStyle != null) {
      start = boxStyle.format(start);
      if (_middle.trim().isNotEmpty) padded = boxStyle.format(padded);
      end = boxStyle.format(end);
    }

    return "$start$padded$end";
  }

  void write(
    Console console,
    int width, [
    String? content,
    int? contentLength,
  ]) {
    final cursor = console.cursorPosition;
    console.write(formatLine(width, content));
    if (cursor != null && content != null) {
      console.cursorPosition = Coordinate(
        cursor.row,
        cursor.col + 2 + (contentLength ?? content.length),
      );
    }
  }
}
