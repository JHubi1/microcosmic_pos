import 'dart:io';

import 'package:dart_console/dart_console.dart';

import '../utils/ansi.dart';
import '../utils/l10n.dart';
import 'terminal_box.dart';

Future<void> enterToContinue(
  Console console, [
  bool force = false,
  bool contained = true,
]) async {
  final l10n = L10n.instance;
  if (stdin.hasTerminal && force) {
    if (contained) {
      TerminalBox.contents.write(
        console,
        (console.windowWidth / 2).ceil(),
        "  ${l10n["pressEnterToContinue"]}",
        2 + l10n["pressEnterToContinue"].length,
      );
    } else {
      console.write(l10n["pressEnterToContinue"]);
    }

    while (true) {
      final pressedKey = console.readKey();
      if (pressedKey.isControl &&
          pressedKey.controlChar == ControlCharacter.enter) {
        break;
      } else if (pressedKey.isControl &&
          pressedKey.controlChar == ControlCharacter.ctrlC) {
        await AnsiControl.fullscreenBufferEnd(console);
      }
    }
  } else {
    TerminalBox.contents.write(
      console,
      (console.windowWidth / 2).ceil(),
      "  ${l10n["continuingIn2Seconds"]}",
      2 + l10n["continuingIn2Seconds"].length,
    );
    await Future.delayed(const Duration(seconds: 2));
  }
}
