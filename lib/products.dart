import 'package:intl/intl.dart';

import 'utils/currency.dart';
import 'utils/l10n.dart';

class Brand {
  final String headerLine;
  final String? footerLine;
  final bool headerLineUppercase;
  final bool footerLineUppercase;
  final ({String header, double headerWidth, String footer, double footerWidth})
  images;

  List<String> formatHeaderLine() =>
      (headerLineUppercase ? headerLine.toUpperCase() : headerLine)
          .trim()
          .split("\n");
  List<String>? formatFooterLine() =>
      (footerLineUppercase ? footerLine?.toUpperCase() : footerLine)
          ?.trim()
          .split("\n");

  T formatImageHeaderWidth<T extends num>(T base) {
    final width = images.headerWidth;
    final fallback = Brand.fallback().images.headerWidth;
    if (width == fallback) return base;
    final tmp = base * (width / fallback);
    return ((T == int) ? tmp.round() : tmp) as T;
  }

  T formatImageFooterWidth<T extends num>(T base) {
    final width = images.footerWidth;
    final fallback = Brand.fallback().images.footerWidth;
    if (width == fallback) return base;
    final tmp = base * (width / fallback);
    return ((T == int) ? tmp.round() : tmp) as T;
  }

  Brand._({
    required this.headerLine,
    required this.footerLine,
    required this.headerLineUppercase,
    required this.footerLineUppercase,
    required this.images,
  });

  Brand.fallback()
    : headerLine = L10n.instance["receipt"],
      footerLine = null,
      headerLineUppercase = true,
      footerLineUppercase = false,
      images = (
        header: "data/images/header.png",
        headerWidth: 2,
        footer: "data/images/footer.png",
        footerWidth: 2,
      );

  Map<String, Object?> toJson() => {
    "headerLine": headerLine,
    "footerLine": footerLine,
    "headerLineUppercase": headerLineUppercase,
    "footerLineUppercase": footerLineUppercase,
    "images": {
      "header": images.header,
      "headerWidth": images.headerWidth,
      "footer": images.footer,
      "footerWidth": images.footerWidth,
    },
  };
  factory Brand.fromJson(dynamic json) {
    final fallback = Brand.fallback();
    switch (json) {
      case final Map map:
        return Brand._(
          headerLine: (map["headerLine"] as String?) ?? fallback.headerLine,
          footerLine: map["footerLine"] as String?,
          headerLineUppercase:
              (map["headerLineUppercase"] as bool?) ??
              fallback.headerLineUppercase,
          footerLineUppercase:
              (map["footerLineUppercase"] as bool?) ??
              fallback.footerLineUppercase,
          images: (map["images"] is Map)
              ? (
                  header:
                      map["images"]["header"] as String? ??
                      fallback.images.header,
                  headerWidth: (map["images"]["headerWidth"] is num)
                      ? (map["images"]["headerWidth"] as num).toDouble()
                      : fallback.images.headerWidth,
                  footer:
                      map["images"]["footer"] as String? ??
                      fallback.images.footer,
                  footerWidth: (map["images"]["footerWidth"] is num)
                      ? (map["images"]["footerWidth"] as num).toDouble()
                      : fallback.images.footerWidth,
                )
              : fallback.images,
        );
      default:
        throw Exception(
          "Could not parse brand data: $json (${json.runtimeType})",
        );
    }
  }
}

enum TaxApply { product, total }

class Tax {
  final String name;
  final double rate;
  final double _fixed;
  final TaxApply apply;

  Tax._({
    required this.name,
    required this.rate,
    required this._fixed,
    required this.apply,
  });

  Map<String, Object?> toJson() => {
    "name": name,
    "rate": rate,
    "fixed": _fixed,
    "apply": apply.name,
  };
  factory Tax.fromJson(dynamic json) {
    switch (json) {
      case final Map map:
        return Tax._(
          name: map["name"] as String,
          rate: (map["rate"] is num) ? (map["rate"] as num).toDouble() : 0.0,
          fixed: (map["fixed"] is num) ? (map["fixed"] as num).toDouble() : 0.0,
          apply: TaxApply.values.byName(map["apply"] as String? ?? "product"),
        );
      default:
        throw Exception(
          "Could not parse tax data: $json (${json.runtimeType})",
        );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Tax &&
      other.name == name &&
      other.rate == rate &&
      other._fixed == _fixed &&
      other.apply == apply;
  @override
  int get hashCode => Object.hash(name, rate, _fixed, apply);

  Cash get fixed => Cash(_fixed, defaultCurrency);

  String type() {
    final part1 = rate != 0
        ? NumberFormat.decimalPercentPattern(
            locale: L10n.instance.locale,
            decimalDigits: 0,
          ).format(rate / 100)
        : "";
    final part2 = fixed != Cash(0, defaultCurrency)
        ? fixed.format(withSymbol: true)
        : "";
    return "$part1${(part1.isNotEmpty && part2.isNotEmpty) ? " + " : ""}$part2";
  }

  static ({Map<Tax, Cash> product, Map<Tax, Cash> total}) calculateTax(
    Map<Product, int> products,
  ) {
    final taxDefault = Products.instance.taxDefault;

    final perProduct = <Tax, Cash>{};
    for (final element in products.entries) {
      final product = element.key;
      final quantity = element.value;
      final taxNames = product.tax ?? taxDefault;
      if (taxNames.isEmpty) continue;

      for (var taxName in taxNames) {
        final tax = Products.instance.tax.firstWhere((e) => e.name == taxName);
        if (tax.apply != TaxApply.product) continue;

        final price = product.priceOrZero * quantity;
        final taxAmount = price * (tax.rate / 100) + tax.fixed * quantity;
        perProduct[tax] =
            (perProduct[tax] ?? Cash(0, defaultCurrency)) + taxAmount;
      }
    }

    final totalTax = products.keys.fold(<Tax>[], (p, e) {
      final taxNames = e.tax ?? taxDefault;
      for (var taxName in taxNames) {
        final tax = Products.instance.tax.firstWhere((t) => t.name == taxName);
        if (tax.apply == TaxApply.total && !p.contains(tax)) p.add(tax);
      }
      return p;
    });
    final inTotal = Map<Tax, Cash>.fromEntries(
      totalTax.map((tax) {
        final totalPrice = products.entries
            .where((e) {
              final taxNames = e.key.tax ?? taxDefault;
              return taxNames.contains(tax.name);
            })
            .fold<Cash>(
              Cash(0, defaultCurrency),
              (p, e) => p + e.key.priceOrZero * e.value,
            );
        return MapEntry(tax, totalPrice * (tax.rate / 100) + tax.fixed);
      }),
    );

    final perProductOrdered = Map.fromEntries(
      perProduct.entries.toList()..sort(
        (a, b) => Products.instance.tax
            .indexOf(a.key)
            .compareTo(Products.instance.tax.indexOf(b.key)),
      ),
    );
    final inTotalOrdered = Map.fromEntries(
      inTotal.entries.toList()..sort(
        (a, b) => Products.instance.tax
            .indexOf(a.key)
            .compareTo(Products.instance.tax.indexOf(b.key)),
      ),
    );

    return (product: perProductOrdered, total: inTotalOrdered);
  }
}

class Product {
  final String id;
  final String? name;
  final String? note;
  final double? _price;
  final List<String>? tax;
  final String? searchHint;
  final bool requireSignature;

  Product._({
    required this.id,
    required this.name,
    required this.note,
    required this._price,
    required this.tax,
    required this.searchHint,
    required this.requireSignature,
  });

  Map<String, Object?> toJson() => {
    "id": id,
    "name": name,
    "note": note,
    "price": _price,
    "tax": tax,
    "searchHint": searchHint,
    "requireSignature": requireSignature,
  };
  factory Product.fromJson(dynamic json) {
    switch (json) {
      case final String id:
        return Product._(
          id: id,
          name: null,
          note: null,
          price: null,
          tax: [],
          searchHint: null,
          requireSignature: false,
        );
      case final Map map:
        return Product._(
          id: map["id"] as String,
          name: map["name"] as String?,
          note: map["note"] as String?,
          price: (map["price"] is num)
              ? (map["price"] as num).toDouble()
              : null,
          tax: (map["tax"] is List)
              ? (map["tax"] as List).map((e) => e.toString()).toList()
              : ((map["tax"] is String) ? [map["tax"] as String] : null),
          searchHint: map["searchHint"] as String?,
          requireSignature: (map["requireSignature"] as bool?) ?? false,
        );
      default:
        throw Exception(
          "Could not parse product data: $json (${json.runtimeType})",
        );
    }
  }

  Cash? get price => _price != null ? Cash(_price, defaultCurrency) : null;
  Cash get priceOrZero => _price != null
      ? Cash(_price, defaultCurrency)
      : Cash(0.0, defaultCurrency);

  String format() {
    if (name != null) return name!;
    return id
        .split(RegExp(r"(?=[A-Z])"))
        .map((e) => e.substring(0, 1).toUpperCase() + e.substring(1))
        .join(" ");
  }
}

class Products {
  static late final Products instance;

  final Brand brand;
  final List<String> taxDefault;
  final List<Tax> tax;
  final List<Product> products;

  Products._({
    required this.brand,
    required this.taxDefault,
    required this.tax,
    required this.products,
  });

  Map<String, Object?> toJson() => {
    "brand": brand.toJson(),
    "taxDefault": taxDefault,
    "tax": tax.map((e) => e.toJson()).toList(),
    "products": products.map((e) => e.toJson()).toList(),
  };
  factory Products.fromJson(dynamic json) {
    switch (json) {
      case final Map map:
        final brand = (map["brand"] is Map)
            ? Brand.fromJson(map["brand"])
            : Brand.fallback();

        final taxDefault = (map["taxDefault"] is List)
            ? (map["taxDefault"] as List).map((e) => e.toString()).toList()
            : ((map["taxDefault"] is String)
                  ? [map["taxDefault"] as String]
                  : <String>[]);
        final tax = (map["tax"] is List)
            ? (map["tax"] as List).map(Tax.fromJson).toList()
            : <Tax>[];

        final products = (map["products"] is List)
            ? (map["products"] as List).map(Product.fromJson).toList()
            : <Product>[];

        if (!taxDefault.every((t) => tax.any((e) => e.name == t))) {
          throw Exception(
            "Undefined default tax: ${taxDefault.where((t) => !tax.any((e) => e.name == t)).join(", ")}",
          );
        }
        if (!products.every(
          (p) => p.tax?.every((t) => tax.any((e) => e.name == t)) ?? true,
        )) {
          throw Exception(
            "Undefined tax for product: ${products.where((p) => !(p.tax?.every((t) => tax.any((e) => e.name == t)) ?? true)).map((p) => "${p.id} (${p.tax})").join(", ")}",
          );
        }

        return Products._(
          brand: brand,
          taxDefault: taxDefault,
          tax: tax,
          products: products,
        );
      default:
        throw Exception(
          "Could not parse products data: $json (${json.runtimeType})",
        );
    }
  }
}
