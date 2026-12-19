import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/menu.dart';
import '../models/table.dart';
import '../services/api_client.dart';

class PosProvider extends ChangeNotifier {
  Menu? _menu;
  List<RestaurantTable> _tables = [];
  final List<CartItem> _cart = [];

  double _discount = 0;

  bool _loadingMenu = false;
  bool _loadingTables = false;

  String? _error;

  // Existing held-order editing mode.
  int? _editingHeldOrderId;
  String? _editingTableNo;

  bool get isAddingToHeldOrder => _editingHeldOrderId != null;

  int? get editingHeldOrderId => _editingHeldOrderId;

  String? get editingTableNo => _editingTableNo;

  Menu? get menu => _menu;

  List<RestaurantTable> get tables => _tables;

  List<CartItem> get cart => List.unmodifiable(_cart);

  double get discount => _discount;

  bool get loadingMenu => _loadingMenu;

  bool get loadingTables => _loadingTables;

  String? get error => _error;

  bool get isEmpty => _cart.isEmpty;

  int get cartCount => _cart.fold(
    0,
        (sum, item) => sum + item.qty,
  );

  // Totals (VAT-inclusive).
  // unitPrice already includes paid extras.
  // Preparation notes do not affect totals.
  double get itemsTotal => _cart.fold(
    0.0,
        (sum, item) => sum + item.lineTotal,
  );

  double get afterDiscount => itemsTotal - _discount;

  double get subTotal => afterDiscount / 1.05;

  double get vatAmount => afterDiscount - subTotal;

  double get netTotal => afterDiscount;

  /// Start adding products to an existing held table order.
  ///
  /// The cart starts empty because the API merges new items
  /// with the existing order on the server.
  void beginHeldOrderEdit({
    required int orderId,
    required String tableNo,
  }) {
    if (orderId <= 0) {
      throw ArgumentError('Invalid held order ID');
    }

    _cart.clear();
    _discount = 0;

    _editingHeldOrderId = orderId;
    _editingTableNo = tableNo;

    notifyListeners();
  }

  /// Submit only the newly selected items to the existing held order.
  Future<Map<String, dynamic>> submitItemsToHeldOrder() async {
    final orderId = _editingHeldOrderId;

    if (orderId == null) {
      throw Exception('No held order is currently selected');
    }

    if (_cart.isEmpty) {
      throw Exception('Please add at least one item');
    }

    // Includes each item's preparation notes.
    final items = _cart.map((item) => item.toApiJson()).toList();

    // The API merges these new items with the existing order.
    // Do not include the original order items here.
    final response = await ApiClient().orderAddItems(
      orderId: orderId,
      items: items,
    );

    _cart.clear();
    _discount = 0;

    _editingHeldOrderId = null;
    _editingTableNo = null;

    notifyListeners();

    return response;
  }

  /// Cancel the add-items mode and return to normal POS checkout.
  void cancelHeldOrderEdit() {
    _cart.clear();
    _discount = 0;

    _editingHeldOrderId = null;
    _editingTableNo = null;

    notifyListeners();
  }

  Future<void> loadMenu() async {
    _loadingMenu = true;
    _error = null;

    notifyListeners();

    try {
      final response = await ApiClient().menu();
      _menu = Menu.fromJson(response);
    } catch (e) {
      _error = e.toString();
    } finally {
      _loadingMenu = false;
      notifyListeners();
    }
  }

  Future<void> loadTables() async {
    _loadingTables = true;

    notifyListeners();

    try {
      final response = await ApiClient().tables();

      final list = (response['tables'] as List? ?? [])
          .map(
            (table) => RestaurantTable.fromJson(
          table as Map<String, dynamic>,
        ),
      )
          .toList();

      _tables = list;
    } catch (_) {
      _tables = [];
    } finally {
      _loadingTables = false;
      notifyListeners();
    }
  }

  void addItem(CartItem item) {
    final index = _cart.indexWhere(
          (cartItem) => cartItem.lineKey == item.lineKey,
    );

    if (index >= 0) {
      _cart[index].qty += item.qty;
    } else {
      _cart.add(item);
    }

    notifyListeners();
  }

  void updateQty(String lineKey, int delta) {
    final index = _cart.indexWhere(
          (item) => item.lineKey == lineKey,
    );

    if (index < 0) return;

    _cart[index].qty += delta;

    if (_cart[index].qty <= 0) {
      _cart.removeAt(index);
    }

    notifyListeners();
  }

  void removeItem(String lineKey) {
    _cart.removeWhere(
          (item) => item.lineKey == lineKey,
    );

    notifyListeners();
  }

  /// Update preparation instructions for one cart line.
  ///
  /// Pass null or an empty string to clear the instructions.
  /// This does not change quantity, extras, price, discount, or VAT.
  void updateItemNotes(String lineKey, String? notes) {
    final index = _cart.indexWhere(
          (item) => item.lineKey == lineKey,
    );

    if (index < 0) return;

    final cleanedNotes = notes?.trim();

    _cart[index].notes =
    cleanedNotes == null || cleanedNotes.isEmpty
        ? null
        : cleanedNotes;

    notifyListeners();
  }

  void setDiscount(double value) {
    _discount = value.clamp(0, itemsTotal).toDouble();

    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    _discount = 0;

    notifyListeners();
  }

  Future<Map<String, dynamic>> submitOrder({
    required String orderType,
    int? tableId,
    String? tableNo,
  }) async {
    if (_cart.isEmpty) {
      throw Exception('Cart is empty');
    }

    // Includes each item's preparation notes.
    final items = _cart.map((item) => item.toApiJson()).toList();

    final response = await ApiClient().orderCreate(
      items: items,
      orderType: orderType,
      tableId: tableId,
      tableNo: tableNo,
      discount: _discount,
    );

    clearCart();

    return response;
  }

  Future<Map<String, dynamic>> payOrder({
    required int orderId,
    required String method,
    double? tendered,
    double? changeGiven,
  }) async {
    return await ApiClient().orderPay(
      orderId: orderId,
      method: method,
      tendered: tendered,
      changeGiven: changeGiven,
    );
  }
}