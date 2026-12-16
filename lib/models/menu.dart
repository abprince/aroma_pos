class Category {
  final int id;
  final String name;
  final int sortOrder;

  Category({required this.id, required this.name, required this.sortOrder});

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: j['id'] as int,
    name: j['name'] as String? ?? '',
    sortOrder: j['sort_order'] as int? ?? 0,
  );
}

class Variant {
  final int id;
  final String variantName;
  final double price;
  final bool isDefault;

  Variant({
    required this.id,
    required this.variantName,
    required this.price,
    required this.isDefault,
  });

  factory Variant.fromJson(Map<String, dynamic> j) => Variant(
    id: j['id'] as int,
    variantName: j['variant_name'] as String? ?? '',
    price: double.tryParse('${j['price']}') ?? 0,
    isDefault: (j['is_default'] as int? ?? 0) == 1,
  );
}

// ─── NEW: Addon items and groups ───
class AddonItem {
  final int id;
  final String name;
  final double price;

  AddonItem({required this.id, required this.name, required this.price});

  factory AddonItem.fromJson(Map<String, dynamic> j) => AddonItem(
    id: j['id'] as int,
    name: j['name'] as String? ?? '',
    price: double.tryParse('${j['price']}') ?? 0,
  );
}

class AddonGroup {
  final int groupId;
  final String groupName;
  final List<AddonItem> items;

  AddonGroup({
    required this.groupId,
    required this.groupName,
    required this.items,
  });

  factory AddonGroup.fromJson(Map<String, dynamic> j) => AddonGroup(
    groupId: j['group_id'] as int? ?? 0,
    groupName: j['group_name'] as String? ?? '',
    items: (j['items'] as List? ?? [])
        .map((i) => AddonItem.fromJson(i as Map<String, dynamic>))
        .toList(),
  );
}

class ComboComponent {
  final int componentProductId;
  final String componentName;
  final double qty;

  ComboComponent({
    required this.componentProductId,
    required this.componentName,
    required this.qty,
  });

  factory ComboComponent.fromJson(Map<String, dynamic> j) => ComboComponent(
    componentProductId: j['component_product_id'] as int,
    componentName: j['component_name'] as String? ?? '',
    qty: double.tryParse('${j['qty']}') ?? 1,
  );
}

class Product {
  final int id;
  final int categoryId;
  final String name;
  final double price;
  final String? image;
  final String? sku;
  final List<Variant> variants;
  final List<AddonGroup> extras;    // ← NEW
  final List<ComboComponent> comboComponents;
  final bool hasVariants;
  final bool hasExtras;             // ← NEW
  final bool hasCombo;

  Product({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    this.image,
    this.sku,
    required this.variants,
    required this.extras,
    required this.comboComponents,
    required this.hasVariants,
    required this.hasExtras,
    required this.hasCombo,
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: j['id'] as int,
    categoryId: j['category_id'] as int? ?? 0,
    name: j['name'] as String? ?? '',
    price: double.tryParse('${j['price']}') ?? 0,
    image: j['image'] as String?,
    sku: j['sku'] as String?,
    variants: (j['variants'] as List? ?? [])
        .map((v) => Variant.fromJson(v as Map<String, dynamic>))
        .toList(),
    extras: (j['extras'] as List? ?? [])
        .map((e) => AddonGroup.fromJson(e as Map<String, dynamic>))
        .toList(),
    comboComponents: (j['combo_components'] as List? ?? [])
        .map((c) => ComboComponent.fromJson(c as Map<String, dynamic>))
        .toList(),
    hasVariants: j['has_variants'] as bool? ?? false,
    hasExtras: j['has_extras'] as bool? ?? false,
    hasCombo: j['has_combo'] as bool? ?? false,
  );
}

class Menu {
  final List<Category> categories;
  final List<Product> products;

  Menu({required this.categories, required this.products});

  factory Menu.fromJson(Map<String, dynamic> j) => Menu(
    categories: (j['categories'] as List? ?? [])
        .map((c) => Category.fromJson(c as Map<String, dynamic>))
        .toList(),
    products: (j['products'] as List? ?? [])
        .map((p) => Product.fromJson(p as Map<String, dynamic>))
        .toList(),
  );
}