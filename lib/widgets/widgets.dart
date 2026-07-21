import '../utils/ansi.dart';

export 'confirmation_input.dart';
export 'product_input.dart';
export 'terminal_box.dart';

final ask = AnsiEscape.green.format("?");
final exclaim = AnsiEscape.red.format("!");
final inform = AnsiEscape.blue.format("i");
