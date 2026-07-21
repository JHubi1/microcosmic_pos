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

class Product {
  final String id;
  final String? name;
  final double? price;

  Product._({required this.id, required this.name, required this.price});

  factory Product.fromJson(dynamic json) {
    switch (json) {
      case final String id:
        return Product._(id: id, name: null, price: null);
      case final Map map:
        return Product._(
          id: map["id"] as String,
          name: map["name"] as String?,
          price: (map["price"] is num)
              ? (map["price"] as num).toDouble()
              : null,
        );
      default:
        throw Exception(
          "Could not parse product data: $json (${json.runtimeType})",
        );
    }
  }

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
  final List<Product> products;

  Products._({required this.brand, required this.products});

  factory Products.fromJson(dynamic json) {
    switch (json) {
      case final Map map:
        return Products._(
          brand: (map["brand"] is Map)
              ? Brand.fromJson(map["brand"])
              : Brand.fallback(),
          products: (map["products"] is List)
              ? (map["products"] as List).map(Product.fromJson).toList()
              : [],
        );
      default:
        throw Exception(
          "Could not parse products data: $json (${json.runtimeType})",
        );
    }
  }
}
