import 'menu.dart';

class CartExtra {
  final String name;
  final double price;

  CartExtra({required this.name, required this.price});

  factory CartExtra.fromAddon(AddonItem item) =>
      CartExtra(name: item.name, price: item.price);

  Map<String, dynamic> toJson() => {'name': name, 'price': price};

  static CartExtra fromJson(Map<String, dynamic> j) => CartExtra(
    name: j['name'] as String? ?? '',
    price: double.tryParse('${j['price']}') ?? 0,
  );
}

class CartItem {
  final int productId;
  final String productName;
  final double basePrice;    // base or variant price (NO extras)
  final int? variantId;
  final String? variantName;
  final String? notes;
  final List<CartExtra> extras;
  int qty;

  CartItem({
    required this.productId,
    required this.productName,
    required this.basePrice,
    this.variantId,
    this.variantName,
    this.notes,
    List<CartExtra>? extras,
    this.qty = 1,
  }) : extras = extras ?? [];

  // Unit price = base + all extras
  double get unitPrice {
    double extraSum = extras.fold(0.0, (s, e) => s + e.price);
    return basePrice + extraSum;
  }

  String get lineKey {
    final v = variantId != null ? 'v$variantId' : 'v0';
    final ex = extras.map((e) => e.name).toList()..sort();
    final exKey = ex.isEmpty ? 'none' : ex.join('|');
    return '${productId}_${v}_$exKey';
  }

  double get lineTotal => unitPrice * qty;

  Map<String, dynamic> toApiJson() => {
    'product_id': productId,
    'product_name': productName,
    'qty': qty,
    'unit_price': unitPrice,       // includes extras
    'variant_id': variantId,
    'variant_name': variantName,
    'notes': notes,
    'extras': extras.map((e) => e.toJson()).toList(),   // ← sends to backend
  };
}