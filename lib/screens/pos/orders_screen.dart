
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../services/api_client.dart';
import '../../services/push_notification_service.dart';
import '../../utils/time_utils.dart';
import 'widgets/payment_modal.dart';
import 'widgets/checkout_success.dart';

class _OrderBadge {
  final Color color;
  final Color background;
  final String label;
  final IconData icon;

  const _OrderBadge(
      this.color,
      this.background,
      this.label,
      this.icon,
      );
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> _orders = [];

  bool _loading = true;
  String? _error;

  String _filter = 'all';

  StreamSubscription? _tapSub;

  final NumberFormat _currencyFormat = NumberFormat('#,##0.00');

  int? _orderId(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  double _amount(dynamic value) {
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  void initState() {
    super.initState();

    _load();

    _tapSub = PushNotificationService.onNotificationTap.listen(
          (payload) async {
        final id = int.tryParse(payload);
        if (id == null) return;

        await _load();

        if (!mounted) return;

        final match = _orders.firstWhere(
              (order) => _orderId(order['id']) == id,
          orElse: () => <String, dynamic>{},
        );

        if (match.isNotEmpty) {
          _openOrderDetail(match);
        }
      },
    );
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await ApiClient().myOrders(status: _filter);

      final dynamic rawOrders = res['orders'];

      if (rawOrders is! List) {
        throw Exception(
          'Unexpected API response: the orders list was not returned.',
        );
      }

      final List<Map<String, dynamic>> loadedOrders = [];

      for (final item in rawOrders) {
        if (item is Map) {
          loadedOrders.add(
            Map<String, dynamic>.from(item),
          );
        }
      }

      if (!mounted) return;

      setState(() {
        _orders = loadedOrders;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _reprint(Map<String, dynamic> order) async {
    final id = _orderId(order['id']);

    if (id == null) {
      _showMessage('Invalid order ID.', isError: true);
      return;
    }

    try {
      await ApiClient().reprint(id);

      if (!mounted) return;

      _showMessage('Sent to printer');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Failed: $e', isError: true);
    }
  }

  Future<void> _payOrder(Map<String, dynamic> order) async {
    final id = _orderId(order['id']);

    if (id == null) {
      _showMessage('Invalid order ID.', isError: true);
      return;
    }

    final total = _amount(order['net_total']);

    final payment = await showDialog<PaymentResult>(
      context: context,
      builder: (_) => PaymentModal(total: total),
    );

    if (payment == null || !mounted) return;

    try {
      await ApiClient().orderPay(
        orderId: id,
        method: payment.method,
        tendered: payment.tendered,
        changeGiven: payment.changeGiven,
      );

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (_) => CheckoutSuccessDialog(
          orderNo: order['order_no']?.toString() ?? '',
          total: total,
          method: payment.method,
        ),
      );

      if (mounted) {
        await _load();
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage('Payment failed: $e', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        isError ? AppColors.danger : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgGray,
      appBar: AppBar(
        backgroundColor: AppColors.cardWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Orders',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Track and manage your orders',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: AppColors.bgGray,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: IconButton(
              tooltip: 'Refresh orders',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.textDark,
                size: 21,
              ),
              onPressed: _loading ? null : _load,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildFilterBar(),
            Expanded(
              child: _loading
                  ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              )
                  : _error != null
                  ? _buildErrorState()
                  : RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _load,
                child: _orders.isEmpty
                    ? _buildEmptyState()
                    : _buildOrdersList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    final filters = [
      ('all', 'All', Icons.grid_view_rounded),
      ('held', 'Open', Icons.receipt_long_rounded),
      ('paid', 'Paid', Icons.check_circle_outline_rounded),
      ('voided', 'Voided', Icons.cancel_outlined),
    ];

    return Container(
      width: double.infinity,
      color: AppColors.cardWhite,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((filter) {
            final active = _filter == filter.$1;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (_filter == filter.$1) return;

                  setState(() {
                    _filter = filter.$1;
                  });

                  _load();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.primary
                        : AppColors.bgGray,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active
                          ? AppColors.primary
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        filter.$3,
                        size: 15,
                        color: active
                            ? Colors.white
                            : AppColors.textMuted,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        filter.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? Colors.white
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.48,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.cloud_off_rounded,
                      size: 36,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Could not load orders',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _error ?? 'An unexpected error occurred.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Try Again'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersList() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 850;

        final columns = constraints.maxWidth >= 1250
            ? 3
            : constraints.maxWidth >= 850
            ? 2
            : 1;

        if (columns == 1) {
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: _orders.length,
            separatorBuilder: (_, __) =>
            const SizedBox(height: 12),
            itemBuilder: (_, i) => _buildOrderCard(_orders[i]),
          );
        }

        return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: isWide ? 175 : 180,
          ),
          itemCount: _orders.length,
          itemBuilder: (_, i) => _buildOrderCard(_orders[i]),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.48,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No orders found',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _filter == 'all'
                      ? 'Your orders will appear here.'
                      : 'There are no ${_filter == 'held' ? 'open' : _filter} orders.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 17,
                  ),
                  label: const Text('Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(
                      color: AppColors.primary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<_OrderBadge> _badgesFor(
      Map<String, dynamic> order,
      ) {
    final status = (order['status'] ?? 'paid').toString();
    final kitchen = (order['kitchen_status'] ?? '').toString();

    final badges = <_OrderBadge>[];

    final kitchenDone =
        kitchen == 'served' || kitchen == 'archived';

    if (status == 'paid') {
      badges.add(
        const _OrderBadge(
          AppColors.success,
          AppColors.successSoft,
          'PAID',
          Icons.check_circle_rounded,
        ),
      );

      if (kitchenDone) {
        badges.add(
          const _OrderBadge(
            AppColors.primary,
            AppColors.primarySoft,
            'DELIVERED',
            Icons.room_service_rounded,
          ),
        );
      }

      return badges;
    }

    if (status == 'voided') {
      badges.add(
        const _OrderBadge(
          AppColors.danger,
          AppColors.dangerSoft,
          'VOIDED',
          Icons.cancel_rounded,
        ),
      );

      return badges;
    }

    badges.add(
      const _OrderBadge(
        AppColors.warning,
        AppColors.warningSoft,
        'OPEN',
        Icons.receipt_long_rounded,
      ),
    );

    if (kitchen == 'new') {
      badges.add(
        const _OrderBadge(
          AppColors.warning,
          AppColors.warningSoft,
          'PENDING',
          Icons.schedule_rounded,
        ),
      );
    } else if (kitchen == 'in_progress') {
      badges.add(
        const _OrderBadge(
          AppColors.info,
          AppColors.infoSoft,
          'PREPARING',
          Icons.restaurant_rounded,
        ),
      );
    } else if (kitchen == 'ready') {
      badges.add(
        const _OrderBadge(
          AppColors.primary,
          AppColors.primarySoft,
          'READY',
          Icons.notifications_active_rounded,
        ),
      );
    } else if (kitchenDone) {
      badges.add(
        const _OrderBadge(
          AppColors.success,
          AppColors.successSoft,
          'SERVED',
          Icons.room_service_rounded,
        ),
      );
    }

    return badges;
  }

  Widget _buildOrderCard(
      Map<String, dynamic> order,
      ) {
    final total = _amount(order['net_total']);

    final method =
    (order['payment_method'] ?? '').toString();

    final badges = _badgesFor(order);

    final isDineIn = order['order_type'] == 'dine_in';

    final location = isDineIn
        ? 'Table ${order['table_no'] ?? '-'}'
        : 'Takeaway';

    return Material(
      color: AppColors.cardWhite,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _openOrderDetail(order),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.borderLight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order['order_no']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                            letterSpacing: 0.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              isDineIn
                                  ? Icons.table_restaurant_rounded
                                  : Icons.shopping_bag_outlined,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                location,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: badges
                        .map(
                          (badge) => Padding(
                        padding: const EdgeInsets.only(
                          bottom: 4,
                        ),
                        child: _statusPill(badge),
                      ),
                    )
                        .toList(),
                  ),
                ],
              ),

              // Fixed spacing instead of Spacer.
              // A Spacer cannot be used here because the card is
              // inside a vertically scrolling list.
              const SizedBox(height: 12),

              Row(
                children: [
                  const Icon(
                    Icons.access_time_rounded,
                    size: 13,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      formatLocalDateTime(order['created_at']),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (method.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgGray,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        method.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 1,
                color: AppColors.borderLight,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    'TOTAL',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'AED ${_currencyFormat.format(total)}',
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(_OrderBadge badge) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: badge.background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            badge.icon,
            size: 11,
            color: badge.color,
          ),
          const SizedBox(width: 4),
          Text(
            badge.label,
            style: TextStyle(
              color: badge.color,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openOrderDetail(
      Map<String, dynamic> order,
      ) async {
    Map<String, dynamic> fullOrder = order;

    final id = _orderId(order['id']);

    if (id == null) {
      _showMessage('Invalid order ID.', isError: true);
      return;
    }

    try {
      final res = await ApiClient().orderDetail(id);

      final dynamic rawDetail = res['order'];

      if (rawDetail is Map) {
        fullOrder = Map<String, dynamic>.from(rawDetail);
      }
    } catch (e) {
      // Continue with the order summary if detail loading fails.
      debugPrint('Order detail loading failed: $e');
    }

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OrderDetailSheet(
        order: fullOrder,
        onPay: () {
          Navigator.of(context).pop();
          _payOrder(fullOrder);
        },
        onReprint: () => _reprint(fullOrder),
      ),
    );
  }
}

class _OrderDetailSheet extends StatelessWidget {
  final Map<String, dynamic> order;
  final VoidCallback onPay;
  final VoidCallback onReprint;

  const _OrderDetailSheet({
    required this.order,
    required this.onPay,
    required this.onReprint,
  });

  double _amount(dynamic value) {
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(dynamic value) {
    return 'AED ${NumberFormat('#,##0.00').format(_amount(value))}';
  }

  List<dynamic> _extras(dynamic raw) {
    try {
      if (raw == null || raw.toString().isEmpty) {
        return [];
      }

      if (raw is String) {
        final decoded = jsonDecode(raw);
        return decoded is List ? decoded : [];
      }

      return raw is List ? raw : [];
    } catch (_) {
      return [];
    }
  }

  List<Map<String, dynamic>> _items(dynamic raw) {
    if (raw is! List) return [];

    return raw
        .where((item) => item is Map)
        .map(
          (item) => Map<String, dynamic>.from(item as Map),
    )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final status = (order['status'] ?? '').toString();
    final kitchen =
    (order['kitchen_status'] ?? '').toString();
    final method =
    (order['payment_method'] ?? '').toString();

    final items = _items(order['items']);

    final isPaid = status == 'paid';
    final isHeld = status == 'held';

    final kitchenDone = kitchen == 'ready' ||
        kitchen == 'served' ||
        kitchen == 'archived';

    final canPay = isHeld && kitchenDone;

    final isDineIn = order['order_type'] == 'dine_in';

    final subtitle = isDineIn
        ? 'Dine-in · Table ${order['table_no'] ?? '-'}'
        : 'Takeaway';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: const BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(
                  top: 12,
                  bottom: 8,
                ),
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderLight,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ORDER DETAILS',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                order['order_no']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '$subtitle · ${formatLocalDateTime(order['created_at'])}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _detailStatus(status, kitchen),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _sectionTitle(
                      'Order items',
                      '${items.length} items',
                    ),
                    const SizedBox(height: 10),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                        child: Text(
                          'No items',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      )
                    else
                      ...items.map(_buildItem),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: AppColors.bgGray,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          _summaryRow(
                            'Subtotal',
                            _money(order['sub_total']),
                          ),
                          if (_amount(order['discount']) > 0) ...[
                            const SizedBox(height: 9),
                            _summaryRow(
                              'Discount',
                              '- ${_money(order['discount'])}',
                              valueColor: AppColors.success,
                            ),
                          ],
                          const SizedBox(height: 9),
                          _summaryRow(
                            'VAT',
                            _money(order['vat_amount']),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                            child: Divider(
                              height: 1,
                              color: AppColors.borderLight,
                            ),
                          ),
                          _summaryRow(
                            'TOTAL',
                            _money(order['net_total']),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                    if (isPaid && method.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.success,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Paid via',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              method.toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.success,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (isHeld && !canPay) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.warningSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.warning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                kitchen == 'in_progress'
                                    ? Icons.restaurant_rounded
                                    : Icons.schedule_rounded,
                                color: AppColors.warning,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    kitchen == 'in_progress'
                                        ? 'Kitchen is preparing your order'
                                        : 'Waiting for kitchen',
                                    style: const TextStyle(
                                      color: AppColors.textDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    kitchen == 'in_progress'
                                        ? 'Your order is being prepared. Payment will be available once the kitchen marks it as ready.'
                                        : 'Your order has been sent to the kitchen. Payment will be available once the kitchen marks it as ready.',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11.5,
                                      height: 1.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: AppColors.warning,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        kitchen == 'in_progress'
                                            ? 'PREPARING'
                                            : 'PENDING',
                                        style: const TextStyle(
                                          color: AppColors.warning,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (isPaid || canPay)
              Container(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.borderLight,
                    ),
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isPaid ? onReprint : onPay,
                    icon: Icon(
                      isPaid
                          ? Icons.print_rounded
                          : Icons.payments_rounded,
                      size: 19,
                    ),
                    label: Text(
                      isPaid
                          ? 'Reprint Receipt'
                          : 'Collect Payment',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPaid
                          ? AppColors.primary
                          : AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _detailStatus(
      String status,
      String kitchen,
      ) {
    Color color;
    Color background;
    String label;
    IconData icon;

    if (status == 'paid') {
      color = AppColors.success;
      background = AppColors.successSoft;
      label = 'PAID';
      icon = Icons.check_circle_rounded;
    } else if (status == 'voided') {
      color = AppColors.danger;
      background = AppColors.dangerSoft;
      label = 'VOIDED';
      icon = Icons.cancel_rounded;
    } else if (kitchen == 'ready') {
      color = AppColors.primary;
      background = AppColors.primarySoft;
      label = 'READY';
      icon = Icons.notifications_active_rounded;
    } else if (kitchen == 'in_progress') {
      color = AppColors.info;
      background = AppColors.infoSoft;
      label = 'PREPARING';
      icon = Icons.restaurant_rounded;
    } else {
      color = AppColors.warning;
      background = AppColors.warningSoft;
      label = 'OPEN';
      icon = Icons.schedule_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(
      String title,
      String trailing,
      ) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const Spacer(),
        Text(
          trailing,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }


  Widget _buildItem(Map<String, dynamic> item) {
    final extras = _extras(item['extras_json']);
    final qtyValue = _amount(item['qty']);

    // Avoid displaying 1.00 when the quantity is a whole number.
    final qtyText = qtyValue == qtyValue.roundToDouble()
        ? qtyValue.toInt().toString()
        : qtyValue.toStringAsFixed(2);

    final productName =
        item['product_name']?.toString() ?? 'Item';

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  productName,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'QTY $qtyText',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _money(item['line_total']),
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          if ((item['notes'] ?? '').toString().trim().isNotEmpty) ...[
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.notes_rounded,
                  size: 13,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item['notes'].toString(),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (extras.isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.only(top: 9),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.borderLight,
                  ),
                ),
              ),
              child: Column(
                children: extras.map((extra) {
                  if (extra is! Map) {
                    return const SizedBox.shrink();
                  }

                  final name =
                      extra['name']?.toString() ?? '';

                  final price = _amount(extra['price']);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 13,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (price > 0)
                          Text(
                            '+ ${_money(price)}',
                            style: const TextStyle(
                              color: AppColors.textDark,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(
      String label,
      String value, {
        bool bold = false,
        Color? valueColor,
      }) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: bold
                ? AppColors.textDark
                : AppColors.textMuted,
            fontSize: bold ? 13 : 11.5,
            fontWeight:
            bold ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? AppColors.textDark,
            fontSize: bold ? 17 : 11.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
