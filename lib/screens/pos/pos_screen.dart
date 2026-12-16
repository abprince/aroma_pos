
import 'package:aroma_waiter/screens/pos/widgets/combined_picker_modal.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../config/theme.dart';
import '../../models/cart_item.dart';
import '../../models/menu.dart';
import '../../models/shift.dart';
import '../../providers/pos_provider.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../dashboard/pin_entry_screen.dart';
import 'orders_screen.dart';
import 'tables_screen.dart';
import 'widgets/cart_panel.dart';
import 'widgets/checkout_success.dart';
import 'widgets/order_type_modal.dart';
import 'widgets/payment_modal.dart';
import 'widgets/product_card.dart';
import 'widgets/table_picker_modal.dart';

class PosScreen extends StatefulWidget {
  final PosProvider? provider;

  const PosScreen({
    super.key,
    this.provider,
  });

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  late final PosProvider _pos;
  late final bool _ownsPos;

  int _selectedCategoryId = 0;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  bool _closing = false;
  bool _togglingBreak = false;

  @override
  void initState() {
    super.initState();
    _pos = widget.provider ?? PosProvider();
    _ownsPos = widget.provider == null;

    _pos.loadMenu().then((_) {
      debugPrint('MENU LOADED: ${_pos.menu?.products.length} products');
      debugPrint('MENU ERROR: ${_pos.error}');

      if (mounted) setState(() {});
    });

    _pos.loadTables();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AuthService>().refreshShiftState();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();

    if (_ownsPos) {
      _pos.dispose();
    }

    super.dispose();
  }

  List<Product> get _filteredProducts {
    if (_pos.menu == null) return [];

    var list = _pos.menu!.products;

    if (_selectedCategoryId > 0) {
      list = list
          .where((p) => p.categoryId == _selectedCategoryId)
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();

      list = list
          .where((p) => p.name.toLowerCase().contains(q))
          .toList();
    }

    return list;
  }

  Future<void> _handleProductTap(Product product) async {
    final hasVariants =
        product.hasVariants && product.variants.isNotEmpty;

    final hasExtras =
        product.hasExtras && product.extras.isNotEmpty;

    if (!hasVariants && !hasExtras) {
      _pos.addItem(
        CartItem(
          productId: product.id,
          productName: product.name,
          basePrice: product.price,
        ),
      );
      return;
    }

    final result = await showDialog<CombinedPickerResult>(
      context: context,
      builder: (_) => CombinedPickerModal(product: product),
    );

    if (result == null) return;

    _pos.addItem(
      CartItem(
        productId: product.id,
        productName: product.name,
        basePrice: result.basePrice,
        variantId: result.variantId,
        variantName: result.variantName,
        extras: result.extras,
      ),
    );
  }

  Future<void> _handleDiscount() async {
    final ctrl = TextEditingController(
      text: _pos.discount > 0
          ? _pos.discount.toStringAsFixed(2)
          : '',
    );

    final value = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Apply Discount'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            hintText: 'Amount in AED',
            prefixIcon: Icon(Icons.percent),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 0.0),
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(ctrl.text) ?? 0,
            ),
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    ctrl.dispose();

    if (value != null) {
      _pos.setDiscount(value);
    }
  }

  Future<void> _handleCheckout() async {

    // ─── Add items to an existing held order ───
    if (_pos.isAddingToHeldOrder) {
      try {
        await _pos.submitItemsToHeldOrder();

        if (!mounted) return;

        // Return to Tables. TablesScreen will refresh the order.
        Navigator.of(context).pop(true);
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add items: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }

      return;
    }

    if (_pos.cart.isEmpty) return;

    final orderType = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const OrderTypeModal(),
    );

    if (orderType == null) return;

    int? tableId;
    String? tableNo;

    if (orderType == 'dine_in') {
      await _pos.loadTables();

      if (!mounted) return;

      final table = await showDialog(
        context: context,
        builder: (_) => TablePickerModal(
          tables: _pos.tables,
          loading: _pos.loadingTables,
        ),
      );

      if (table == null) return;

      tableId = table.id;
      tableNo = table.tableNo;
    }

    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final isDineIn = orderType == 'dine_in';

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Send to Kitchen?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isDineIn
                    ? 'Dine-in · Table $tableNo'
                    : 'Takeaway order',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_pos.cart.length} items',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    'AED ${_pos.netTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'The order will be sent to the kitchen.',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.send_rounded, size: 17),
              label: const Text('Send Order'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      final res = await _pos.submitOrder(
        orderType: orderType,
        tableId: tableId,
        tableNo: tableNo,
      );

      if (!mounted) return;

      final orderId = res['order_id'] as int;
      final orderNo = res['order_no'] as String;
      final netTotal =
      (res['totals'] as Map)['net_total'] as num;
      final total = netTotal.toDouble();

      final payNow = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Order $orderNo Sent!',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                  size: 38,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'The kitchen has received your order.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'AED ${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color: AppColors.primary,
                ),
              ),
              const Text(
                'Order Total',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Pay Later'),
            ),
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              icon: const Icon(
                Icons.payments_rounded,
                size: 17,
              ),
              label: const Text('Collect Payment'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ],
        ),
      );

      if (payNow == true && mounted) {
        final payment = await showDialog<PaymentResult>(
          context: context,
          builder: (_) => PaymentModal(total: total),
        );

        if (payment != null) {
          await _pos.payOrder(
            orderId: orderId,
            method: payment.method,
            tendered: payment.tendered,
            changeGiven: payment.changeGiven,
          );

          if (mounted) {
            await showDialog(
              context: context,
              builder: (_) => CheckoutSuccessDialog(
                orderNo: orderNo,
                total: total,
                method: payment.method,
              ),
            );
          }
        }
      }

      if (mounted) {
        _pos.loadTables();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _toggleBreak() async {
    final auth = context.read<AuthService>();
    final currentlyOnBreak = auth.onBreak;

    if (!currentlyOnBreak) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Start Break?'),
          content: const Text(
            'Your shift timer keeps running, but break time will be '
                'subtracted from your worked hours.\n\n'
                'You can still take orders if a customer needs you.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pop(context, true),
              icon: const Icon(Icons.coffee),
              label: const Text('Start Break'),
            ),
          ],
        ),
      );

      if (confirm != true) return;
    }

    setState(() => _togglingBreak = true);

    try {
      if (currentlyOnBreak) {
        await auth.endBreak();
      } else {
        await auth.startBreak();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              currentlyOnBreak
                  ? 'Break ended — welcome back'
                  : 'Break started',
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingBreak = false);
      }
    }
  }

  Future<void> _closeShift() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Close Shift?'),
        content: const Text(
          'You will need to enter your PIN again next time.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(context, true),
            child: const Text('Close Shift'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _closing = true);

    try {
      final res = await ApiClient().shiftClose();

      final stats = ShiftStats.fromJson(
        res['stats'] as Map<String, dynamic>,
      );

      final shift = res['shift'] as Map<String, dynamic>?;
      final closedShiftId =
      shift != null ? (shift['id'] as int?) : null;

      final auth = context.read<AuthService>();

      auth.setShift(null, null);

      if (closedShiftId != null) {
        auth.setLastClosedShift(closedShiftId);
      }

      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('Shift Closed'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _summaryRow('Orders', '${stats.ordersCount}'),
              _summaryRow(
                'Total Sales',
                'AED ${stats.totalSales.toStringAsFixed(2)}',
              ),
              const Divider(),
              _summaryRow(
                'Cash',
                'AED ${stats.cashTotal.toStringAsFixed(2)}',
              ),
              _summaryRow(
                'Card',
                'AED ${stats.cardTotal.toStringAsFixed(2)}',
              ),
              if (stats.breakTotalSeconds > 0) ...[
                const Divider(),
                _summaryRow(
                  'Shift Duration',
                  stats.durationHuman,
                ),
                _summaryRow(
                  'Break',
                  stats.breakTotalHuman,
                ),
                _summaryRow(
                  'Worked',
                  stats.workedHuman,
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'CASH TO HAND OVER:\n'
                      'AED ${stats.cashTotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                try {
                  await ApiClient().shiftPrintSummary(
                    closedShiftId ?? 0,
                  );

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Summary sent to printer',
                        ),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Print failed: $e'),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.print, size: 18),
              label: const Text('Print Summary'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;

      final errMsg = e.toString().toLowerCase();

      if (errMsg.contains('invalid') ||
          errMsg.contains('expired')) {
        await AppConfig.clearPosToken();

        if (!mounted) return;

        final unlocked = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => const PinEntryScreen(),
          ),
        );

        if (unlocked == true) {
          setState(() => _closing = false);
          _closeShift();
          return;
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _closing = false);
      }
    }
  }

  Widget _summaryRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: const TextStyle(
              color: AppColors.textMuted,
            ),
          ),
          Text(
            v,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 600;

    return ChangeNotifierProvider<PosProvider>.value(
      value: _pos,
      child: Consumer2<PosProvider, AuthService>(
        builder: (context, pos, auth, _) => Scaffold(
          backgroundColor: AppColors.bgGray,
          appBar: AppBar(
            title: Text(
              isCompact ? 'POS' : 'POS Terminal',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              _togglingBreak
                  ? const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                ),
                child: SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                ),
              )
                  : IconButton(
                icon: Icon(
                  auth.onBreak
                      ? Icons.coffee
                      : Icons.coffee_outlined,
                  color: auth.onBreak
                      ? AppColors.warning
                      : null,
                ),
                tooltip: auth.onBreak
                    ? 'End Break'
                    : 'Start Break',
                onPressed: _toggleBreak,
              ),
              IconButton(
                icon: const Icon(
                  Icons.table_restaurant_rounded,
                ),
                tooltip: 'Tables',
                onPressed: () {
                  Navigator.of(context)
                      .push(
                    MaterialPageRoute(
                      builder: (_) => const TablesScreen(),
                    ),
                  )
                      .then((_) => _pos.loadTables());
                },
              ),
              IconButton(
                icon: const Icon(
                  Icons.receipt_long_rounded,
                ),
                tooltip: 'My Orders',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const OrdersScreen(),
                    ),
                  );
                },
              ),
              if (isCompact)
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  onSelected: (value) {
                    if (value == 'close_shift') {
                      _closeShift();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      value: 'close_shift',
                      enabled: !_closing,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.stop_circle_outlined,
                            color: AppColors.danger,
                            size: 19,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _closing
                                ? 'Closing Shift...'
                                : 'Close Shift',
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                TextButton.icon(
                  onPressed: _closing ? null : _closeShift,
                  icon: _closing
                      ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(
                    Icons.stop_circle_outlined,
                    color: AppColors.danger,
                    size: 18,
                  ),
                  label: const Text(
                    'Close Shift',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (auth.onBreak) _buildBreakBanner(auth),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 900;

                      return Row(
                        children: [
                          Expanded(
                            child: _buildMainColumn(
                              availableWidth: isWide
                                  ? constraints.maxWidth - 360
                                  : constraints.maxWidth,
                            ),
                          ),
                          if (isWide) _buildCartPanel(),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          floatingActionButton:
          screenWidth > 900 ? null : _buildMobileCartFab(),
          floatingActionButtonLocation:
          FloatingActionButtonLocation.centerFloat,
        ),
      ),
    );
  }

  Widget _buildBreakBanner(AuthService auth) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 10,
      ),
      color: AppColors.warningSoft,
      child: Row(
        children: [
          const Icon(
            Icons.coffee,
            color: AppColors.warning,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'On break since ${_fmtTime(auth.breakStartedAt)} · '
                  'Orders still allowed',
              style: const TextStyle(
                color: AppColors.warning,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton.icon(
            onPressed:
            _togglingBreak ? null : _toggleBreak,
            icon: const Icon(
              Icons.stop_circle_outlined,
              size: 16,
            ),
            label: const Text(
              'End Break',
              style: TextStyle(fontSize: 12),
            ),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.warning,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
              ),
              minimumSize: const Size(0, 32),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtTime(DateTime? dt) {
    if (dt == null) return '';

    final local = dt.toLocal();

    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildMainColumn({
    required double availableWidth,
  }) {
    return Column(
      children: [
        _buildSearchBar(),
        _buildCategories(),
        Expanded(
          child: _buildProductGrid(
            availableWidth: availableWidth,
          ),
        ),
      ],
    );
  }

  Widget _buildCartPanel() {
    return Consumer<PosProvider>(
      builder: (context, pos, _) {
        return CartPanel(
          key: ValueKey(
            'cart-${pos.cartCount}-${pos.netTotal}',
          ),
          cart: pos.cart,
          itemsTotal: pos.itemsTotal,
          subTotal: pos.subTotal,
          vatAmount: pos.vatAmount,
          netTotal: pos.netTotal,
          discount: pos.discount,
          onClear: pos.clearCart,
          onQtyChange: pos.updateQty,
          onRemove: pos.removeItem,
          onDiscount: _handleDiscount,
          onCheckout: _handleCheckout,
          checkoutLabel: pos.isAddingToHeldOrder
              ? 'ADD ITEMS TO TABLE'
              : 'PROCEED TO CHECKOUT',
        );
      },
    );
  }

  Widget _buildMobileCartFab() {
    return Consumer<PosProvider>(
      builder: (context, pos, _) {
        if (pos.cart.isEmpty) {
          return const SizedBox.shrink();
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _openMobileCart,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  height: 66,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(
                          alpha: 0.25,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(
                            Icons.shopping_bag_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          Positioned(
                            right: -9,
                            top: -8,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              constraints: const BoxConstraints(
                                minWidth: 20,
                                minHeight: 20,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(
                                  20,
                                ),
                              ),
                              child: Text(
                                '${pos.cartCount}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'View Cart',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${pos.cartCount} items · Tap to review',
                              style: TextStyle(
                                color: Colors.white.withValues(
                                  alpha: 0.8,
                                ),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'TOTAL',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            'AED ${pos.netTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openMobileCart() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return ChangeNotifierProvider<PosProvider>.value(
          value: _pos,
          child: Consumer<PosProvider>(
            builder: (context, pos, _) => SizedBox(
              height:
              MediaQuery.of(context).size.height * 0.92,
              child: CartPanel(
                cart: pos.cart,
                itemsTotal: pos.itemsTotal,
                subTotal: pos.subTotal,
                vatAmount: pos.vatAmount,
                netTotal: pos.netTotal,
                discount: pos.discount,
                onClear: pos.clearCart,
                onQtyChange: pos.updateQty,
                onRemove: pos.removeItem,
                onDiscount: () {
                  Navigator.pop(modalContext);
                  _handleDiscount();
                },
                onCheckout: () {
                  Navigator.pop(modalContext);
                  _handleCheckout();
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return Container(
      color: AppColors.cardWhite,
      padding: const EdgeInsets.fromLTRB(
        14,
        12,
        14,
        10,
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (value) {
          setState(() => _searchQuery = value);
        },
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search products...',
          hintStyle: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.primary,
            size: 22,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            tooltip: 'Clear search',
            onPressed: () {
              _searchCtrl.clear();
              setState(() => _searchQuery = '');
            },
            icon: const Icon(
              Icons.close_rounded,
              size: 19,
            ),
          )
              : null,
          filled: true,
          fillColor: AppColors.bgGray,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: AppColors.borderLight,
              width: 0.8,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: AppColors.primary,
              width: 1.3,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategories() {
    final cats = _pos.menu?.categories ?? [];

    return Container(
      color: AppColors.cardWhite,
      height: 58,
      padding: const EdgeInsets.only(bottom: 10),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
        ),
        children: [
          _catChip(0, 'All'),
          ...cats.map(
                (category) => _catChip(
              category.id,
              category.name,
            ),
          ),
        ],
      ),
    );
  }

  Widget _catChip(int id, String label) {
    final active = _selectedCategoryId == id;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) {
          setState(() => _selectedCategoryId = id);
        },
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.bgGray,
        showCheckmark: false,
        labelStyle: TextStyle(
          color: active
              ? Colors.white
              : AppColors.textMuted,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        side: BorderSide(
          color: active
              ? AppColors.primary
              : AppColors.borderLight,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 3,
        ),
      ),
    );
  }

  Widget _buildProductGrid({
    required double availableWidth,
  }) {
    if (_pos.loadingMenu) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_pos.menu == null) {
      return _buildEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load menu',
        subtitle: _pos.error ?? 'Please try again later.',
      );
    }

    final products = _filteredProducts;

    if (products.isEmpty) {
      return _buildEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No products found',
        subtitle: _searchQuery.isNotEmpty
            ? 'Try another search or category.'
            : 'There are no products in this category.',
      );
    }

    final maxExtent = availableWidth < 400
        ? 175.0
        : availableWidth < 650
        ? 185.0
        : 200.0;

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        12,
        14,
        12,
        120,
      ),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: maxExtent,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.75,
      ),
      itemCount: products.length,
      itemBuilder: (_, index) {
        final product = products[index];

        return ProductCard(
          product: product,
          onTap: () => _handleProductTap(product),
        );
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 30,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textDark,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
