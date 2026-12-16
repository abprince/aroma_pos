class TableOrderItem {
  final String productName;
  final int qty;
  final double unitPrice;
  final double lineTotal;
  final String? notes;
  final dynamic extrasJson;

  TableOrderItem({
    required this.productName,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
    this.notes,
    this.extrasJson,
  });

  factory TableOrderItem.fromJson(Map<String, dynamic> j) => TableOrderItem(
    productName: j['product_name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toInt() ?? 0,
    unitPrice: (j['unit_price'] as num?)?.toDouble() ?? 0,
    lineTotal: (j['line_total'] as num?)?.toDouble() ?? 0,
    notes: j['notes'] as String?,
    extrasJson: j['extras_json'],
  );
}

class RestaurantTable {
  final int id;
  final String tableNo;
  final int capacity;
  final int? heldOrderId;
  final String? heldOrderNo;
  final double? heldNetTotal;
  final int? heldUserId;
  final bool isMine;
  final List<TableOrderItem> items;

  RestaurantTable({
    required this.id,
    required this.tableNo,
    required this.capacity,
    this.heldOrderId,
    this.heldOrderNo,
    this.heldNetTotal,
    this.heldUserId,
    this.isMine = true,
    this.items = const [],
  });

  bool get isOccupied => heldOrderId != null;

  factory RestaurantTable.fromJson(Map<String, dynamic> j) => RestaurantTable(
    id: j['id'] as int,
    tableNo: j['table_no'] as String? ?? '',
    capacity: j['capacity'] as int? ?? 0,
    heldOrderId: j['held_order_id'] != null
        ? int.tryParse('${j['held_order_id']}')
        : null,
    heldOrderNo: j['held_order_no'] as String?,
    heldNetTotal: j['held_net_total'] != null
        ? double.tryParse('${j['held_net_total']}')
        : null,
    heldUserId: j['held_user_id'] != null
        ? int.tryParse('${j['held_user_id']}')
        : null,
    isMine: j['is_mine'] as bool? ?? true,
    items: (j['items'] as List? ?? [])
        .map((it) =>
        TableOrderItem.fromJson(it as Map<String, dynamic>))
        .toList(),
  );
}