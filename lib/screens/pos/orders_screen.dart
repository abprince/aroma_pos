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
  final String label;
  final IconData? icon;
  const _OrderBadge(this.color, this.label, [this.icon]);
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String _filter = 'all';
  StreamSubscription? _tapSub;

  @override
  void initState() {
    super.initState();
    _load();

    _tapSub = PushNotificationService.onNotificationTap.listen((payload) async {
      final id = int.tryParse(payload);
      if (id == null) return;
      await _load();
      if (!mounted) return;
      final match = _orders.firstWhere(
            (o) => (o['id'] as int?) == id,
        orElse: () => <String, dynamic>{},
      );
      if (match.isNotEmpty) _openOrderDetail(match);
    });
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient().myOrders(status: _filter);
      final list =
      (res['orders'] as List? ?? []).cast<Map<String, dynamic>>();
      if (mounted) setState(() => _orders = list);
    } catch (_) {
      if (mounted) setState(() => _orders = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reprint(Map<String, dynamic> order) async {
    try {
      await ApiClient().reprint(order['id'] as int);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sent to printer'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _payOrder(Map<String, dynamic> order) async {
    final total = double.tryParse('${order['net_total']}') ?? 0;
    final payment = await showDialog<PaymentResult>(
      context: context,
      builder: (_) => PaymentModal(total: total),
    );
    if (payment == null) return;

    try {
      await ApiClient().orderPay(
        orderId: order['id'] as int,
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
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Payment failed: $e'),
            backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: AppColors.cardWhite,
              padding:
              const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('all', 'All'),
                    _filterChip('held', 'Open'),
                    _filterChip('paid', 'Paid'),
                    _filterChip('voided', 'Voided'),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                onRefresh: _load,
                child: _orders.isEmpty
                    ? ListView(
                  children: const [
                    Padding(
                      padding: EdgeInsets.all(60),
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long,
                              size: 64,
                              color: AppColors.borderLight),
                          SizedBox(height: 12),
                          Text('No orders',
                              style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 14)),
                        ],
                      ),
                    ),
                  ],
                )
                    : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _orders.length,
                  separatorBuilder: (_, __) =>
                  const SizedBox(height: 8),
                  itemBuilder: (_, i) =>
                      _buildOrderCard(_orders[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _filter == key;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) {
          setState(() => _filter = key);
          _load();
        },
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: active ? Colors.white : AppColors.textMuted,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        backgroundColor: AppColors.bgGray,
        side: BorderSide(
          color: active ? AppColors.primary : AppColors.borderLight,
        ),
      ),
    );
  }

  List<_OrderBadge> _badgesFor(Map<String, dynamic> o) {
    final status = (o['status'] ?? 'paid').toString();
    final kitchen = (o['kitchen_status'] ?? '').toString();
    final badges = <_OrderBadge>[];
    final kitchenDone = kitchen == 'served' || kitchen == 'archived';

    if (status == 'paid') {
      badges.add(const _OrderBadge(AppColors.success, 'PAID',
          Icons.check_circle));
      if (kitchenDone) {
        badges.add(const _OrderBadge(AppColors.primary, 'DELIVERED',
            Icons.room_service));
      }
      return badges;
    }
    if (status == 'voided') {
      badges.add(const _OrderBadge(AppColors.danger, 'VOIDED', Icons.cancel));
      return badges;
    }

    badges.add(const _OrderBadge(AppColors.warning, 'OPEN', Icons.receipt));
    if (kitchen == 'new') {
      badges.add(const _OrderBadge(AppColors.warning, 'PENDING', Icons.schedule));
    } else if (kitchen == 'in_progress') {
      badges.add(
          const _OrderBadge(AppColors.info, 'PREPARING', Icons.restaurant));
    } else if (kitchen == 'ready') {
      badges.add(const _OrderBadge(
          AppColors.primary, 'READY', Icons.notifications_active));
    } else if (kitchenDone) {
      badges.add(
          const _OrderBadge(AppColors.success, 'SERVED', Icons.room_service));
    }
    return badges;
  }

  Widget _buildOrderCard(Map<String, dynamic> o) {
    final fmt = NumberFormat('#,##0.00');
    final status = (o['status'] ?? 'paid').toString();
    final method = (o['payment_method'] ?? '').toString();
    final badges = _badgesFor(o);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openOrderDetail(o),
        borderRadius: BorderRadius.circular(12),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        o['order_no'] ?? '',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: badges
                          .map((b) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: _pill(b.color, b.label, b.icon),
                      ))
                          .toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${o['order_type'] == 'dine_in' ? 'Dine-in · Table ${o['table_no']}' : 'Takeaway'}'
                      '${method.isNotEmpty ? ' · ${method.toUpperCase()}' : ''}',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  formatLocalDateTime(o['created_at']),
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'AED ${fmt.format(double.tryParse('${o['net_total']}') ?? 0)}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const Icon(Icons.arrow_forward_ios,
                        size: 12, color: AppColors.textMuted),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(Color color, String text, IconData? icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }

  Future<void> _openOrderDetail(Map<String, dynamic> order) async {
    Map<String, dynamic> fullOrder = order;
    try {
      final res = await ApiClient().orderDetail(order['id'] as int);
      final detail = res['order'] as Map<String, dynamic>?;
      if (detail != null) fullOrder = detail;
    } catch (_) {}

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OrderDetailSheet(
        order: fullOrder,
        onPay: () {
          Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');
    final status = (order['status'] ?? '').toString();
    final kitchen = (order['kitchen_status'] ?? '').toString();
    final method = (order['payment_method'] ?? '').toString();
    final items =
    ((order['items'] as List?) ?? []).cast<Map<String, dynamic>>();
    final isPaid = status == 'paid';
    final isHeld = status == 'held';
    final kitchenDone =
        kitchen == 'ready' || kitchen == 'served' || kitchen == 'archived';
    final canPay = isHeld && kitchenDone;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 16,
        left: 20,
        right: 20,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                order['order_no']?.toString() ?? '',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                _subtitle(order, method),
                style: const TextStyle(
                    color: AppColors.textMuted, fontSize: 12),
              ),
              const Divider(height: 24),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No items',
                      style: TextStyle(color: AppColors.textMuted)),
                )
              else
                ...items.map((it) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${it['qty']}x',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it['product_name']?.toString() ?? '',
                              style: const TextStyle(fontSize: 13),
                            ),
                            if ((it['notes'] ?? '').toString().isNotEmpty)
                              Text(
                                '* ${it['notes']}',
                                style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic),
                              ),
                            if ((it['extras_json'] ?? '')
                                .toString()
                                .isNotEmpty) ...[
                              ...((() {
                                try {
                                  final raw = it['extras_json'];
                                  final List<dynamic> arr = raw is String
                                      ? (jsonDecode(raw) as List<dynamic>)
                                      : (raw as List<dynamic>);
                                  return arr.map((e) {
                                    final ex = e as Map<String, dynamic>;
                                    final name =
                                        ex['name']?.toString() ?? '';
                                    final price =
                                        double.tryParse('${ex['price']}') ??
                                            0;
                                    return Padding(
                                      padding:
                                      const EdgeInsets.only(top: 1),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.add,
                                              size: 11,
                                              color: AppColors.warning),
                                          const SizedBox(width: 3),
                                          Expanded(
                                            child: Text(
                                              name,
                                              style: const TextStyle(
                                                  color: AppColors.warning,
                                                  fontSize: 11,
                                                  fontWeight:
                                                  FontWeight.w600),
                                            ),
                                          ),
                                          if (price > 0)
                                            Text(
                                              'AED ${price.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                  color:
                                                  AppColors.textMuted,
                                                  fontSize: 10.5,
                                                  fontWeight:
                                                  FontWeight.w700),
                                            ),
                                        ],
                                      ),
                                    );
                                  }).toList();
                                } catch (_) {
                                  return <Widget>[];
                                }
                              })()),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        'AED ${fmt.format(double.tryParse('${it['line_total']}') ?? 0)}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                )),
              const Divider(height: 24),
              _row('Subtotal',
                  'AED ${fmt.format(double.tryParse('${order['sub_total']}') ?? 0)}'),
              if ((double.tryParse('${order['discount']}') ?? 0) > 0)
                _row('Discount',
                    '- AED ${fmt.format(double.tryParse('${order['discount']}') ?? 0)}'),
              _row('VAT',
                  'AED ${fmt.format(double.tryParse('${order['vat_amount']}') ?? 0)}'),
              const SizedBox(height: 4),
              _row(
                'TOTAL',
                'AED ${fmt.format(double.tryParse('${order['net_total']}') ?? 0)}',
                bold: true,
              ),
              if (isPaid) ...[
                const SizedBox(height: 8),
                if (method.isNotEmpty) _row('Paid via', method.toUpperCase()),
              ],
              const SizedBox(height: 16),
              if (isPaid)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onReprint,
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Reprint'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
              if (canPay)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onPay,
                    icon: const Icon(Icons.payment, size: 18),
                    label: const Text('Collect Payment'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: AppColors.success,
                    ),
                  ),
                ),
              if (isHeld && !canPay)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.schedule,
                          color: AppColors.warning, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Waiting for kitchen — payment unlocks once the order is ready',
                          style: TextStyle(
                              color: AppColors.warning,
                              fontSize: 12,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: bold ? 14 : 12,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: bold ? AppColors.textDark : AppColors.textMuted)),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 12,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w700)),
        ],
      ),
    );
  }

  String _subtitle(Map<String, dynamic> o, String method) {
    final type = o['order_type'] == 'dine_in'
        ? 'Dine-in · Table ${o['table_no']}'
        : 'Takeaway';
    final time = formatLocalDateTime(o['created_at']);
    return '$type · $time${method.isNotEmpty ? ' · $method' : ''}';
  }
}