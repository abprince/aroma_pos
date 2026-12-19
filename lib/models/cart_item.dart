import 'menu.dart';

class CartExtra {
  final String name;
  final double price;

  CartExtra({
    required this.name,
    required this.price,
  });

  factory CartExtra.fromAddon(AddonItem item) {
    return CartExtra(
      name: item.name,
      price: item.price,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
  };

  static CartExtra fromJson(Map<String, dynamic> j) {
    return CartExtra(
      name: j['name'] as String? ?? '',
      price: double.tryParse('${j['price']}') ?? 0,
    );
  }
}

class CartItem {
  final int productId;
  final String productName;
  final double basePrice;
  final int? variantId;
  final String? variantName;

  // Mutable so preparation instructions can be edited in the cart.
  String? notes;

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

  // Unit price = base price + paid extras.
  // Kitchen preparation notes never affect the price.
  double get unitPrice {
    final extraSum = extras.fold<double>(
      0.0,
          (sum, extra) => sum + extra.price,
    );

    return basePrice + extraSum;
  }

  String get lineKey {
    final variantKey = variantId != null ? 'v$variantId' : 'v0';

    final extraNames = extras.map((extra) => extra.name).toList()
      ..sort();

    final extrasKey =
    extraNames.isEmpty ? 'none' : extraNames.join('|');

    // Notes intentionally do not form part of the line key.
    return '${productId}_${variantKey}_$extrasKey';
  }

  double get lineTotal => unitPrice * qty;

  Map<String, dynamic> toApiJson() {
    return {
      'product_id': productId,
      'product_name': productName,
      'qty': qty,
      'unit_price': unitPrice,
      'variant_id': variantId,
      'variant_name': variantName,
      'notes': notes,
      'extras': extras.map((extra) => extra.toJson()).toList(),
    };
  }
}