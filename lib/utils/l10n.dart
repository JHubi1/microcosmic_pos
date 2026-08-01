import 'dart:convert';
import 'dart:io';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'config.dart';

class L10n {
  static L10n? _instance;
  static L10n get instance =>
      _instance ?? (throw StateError("L10n not loaded yet"));

  final Map<String, Map<String, String>> _data;
  final String locale;

  L10n._(this._data, this.locale);

  static Future<L10n> load(
    Directory l10nDir, [
    Map<String, Object?>? config,
  ]) async {
    final data = <String, Map<String, String>>{};
    for (var file in await l10nDir.list().toList()) {
      if (file is File && file.path.endsWith(".json")) {
        final locale = file.uri.pathSegments.last.split(".").first;
        data[locale] = Map<String, String>.from(
          jsonDecode(await file.readAsString()),
        );
      }
    }

    data.keys.forEach(initializeDateFormatting);

    final locale =
        config?.getOrNull<String>("locale") ??
        (data.keys.contains(Platform.localeName.split("-").first)
            ? Platform.localeName.split("-").first
            : "en");

    final l10n = L10n._(data, locale);
    L10n._instance = l10n;
    return l10n;
  }

  String operator [](String key) {
    assert(
      _data["en"]!.containsKey(key),
      "Missing key '$key' in English localization; should be declared there first.",
    );
    return _data[locale]![key] ?? _data["en"]![key] ?? key;
  }
}

extension PaddedDateFormat on DateFormat {
  DateFormat toPadded() => DateFormat(
    pattern!
        .replaceAllMapped(RegExp(r"M+"), (_) => "MM")
        .replaceAllMapped(RegExp(r"d+"), (_) => "dd"),
    locale,
  );
}
