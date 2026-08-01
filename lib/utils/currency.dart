import 'package:cash/cash.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'l10n.dart';

export 'package:cash/cash.dart';

late final Currency defaultCurrency;

extension CurrencyFormatting on Cash {
  String format({bool withSymbol = false}) {
    final locale = L10n.instance.locale;
    final formatter = NumberFormat.currency(
      locale: locale,
      name: currency.code,
      symbol: currency.symbol,
      decimalDigits: currency.exponent,
    );

    var formatted = formatter.format(value);

    if (!withSymbol) {
      formatted = formatted
          .replaceAll(currency.symbol ?? currency.code, "")
          .trim();
    }

    return formatted;
  }
}
