import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../utils/time_utils.dart';

class TodayActivityScreen extends StatefulWidget {
  const TodayActivityScreen({super.key});

  @override
  State<TodayActivityScreen> createState() => _TodayActivityScreenState();
}

class _TodayActivityScreenState extends State<TodayActivityScreen> {
  Map<String, dynamic>? _data;
  Map<String, dynamic>? _shiftCurrent;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient().myOrders(),
        ApiClient().shiftCurrent(),
      ]);
      if (mounted) {
        setState(() {
          _data = results[0];
          _shiftCurrent = results[1];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─── data accessors ───

  List<Map<String, dynamic>> get _shifts =>
      ((_data?['shifts'] as List?) ?? []).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> get _orders =>
      ((_data?['orders'] as List?) ?? []).cast<Map<String, dynamic>>();
  Map<String, dynamic> get _stats =>
      (_data?['stats'] as Map<String, dynamic>?) ?? {};
  Map<String, dynamic>? get _previousShift =>
      _shiftCurrent?['previous_shift'] as Map<String, dynamic>?;

  double get _cashTotal => _shifts.fold(
      0.0,
          (s, sh) =>
      s + (((sh['stats']?['cash_total'] ?? 0) as num).toDouble()));
  double get _cardTotal => _shifts.fold(
      0.0,
          (s, sh) =>
      s + (((sh['stats']?['card_total'] ?? 0) as num).toDouble()));

  Future<void> _printShiftSummary(int shiftId) async {
    try {
      await ApiClient().shiftPrintSummary(shiftId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shift summary sent to printer'),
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final fmt = NumberFormat('#,##0.00');

    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's Activity"),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _buildError()
            : RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildShiftBanner(auth),
              if (_previousShift != null) ...[
                const SizedBox(height: 12),
                _buildPreviousShiftCard(fmt),
              ],
              const SizedBox(height: 16),
              _buildSummaryCard(fmt),
              const SizedBox(height: 16),
              _buildOrdersGrouped(fmt),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.danger),
            const SizedBox(height: 12),
            Text('Failed to load: $_error',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildShiftBanner(AuthService auth) {
    final hasActive = auth.shiftOpenedAt != null;
    final color = hasActive ? AppColors.success : AppColors.textMuted;
    final bgColor = hasActive ? AppColors.successSoft : AppColors.bgGray;
    final icon = hasActive ? Icons.play_circle : Icons.check_circle;
    final label = hasActive ? 'Shift Active' : 'Shift Closed';
    final detail = hasActive
        ? 'Started at ${_fmtDateTime(auth.shiftOpenedAt)}'
        : 'No open shift';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(detail,
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12)),
              ],
            ),
          ),
          if (auth.onBreak)
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.coffee,
                      size: 12, color: AppColors.warning),
                  SizedBox(width: 4),
                  Text('ON BREAK',
                      style: TextStyle(
                          color: AppColors.warning,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreviousShiftCard(NumberFormat fmt) {
    final prev = _previousShift!;
    final st = (prev['stats'] as Map<String, dynamic>?) ?? {};
    final id = prev['id'] as int?;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history,
                  color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              const Text('Previous Shift',
                  style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3)),
              const Spacer(),
              if (id != null)
                TextButton.icon(
                  onPressed: () => _printShiftSummary(id),
                  icon: const Icon(Icons.print, size: 14),
                  label: const Text('Print',
                      style: TextStyle(fontSize: 11)),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_fmtDateTime(prev['opened_at'])} → ${_fmtDateTime(prev['closed_at'])}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _miniMetric('Worked',
                  st['worked_human'] as String? ?? '0h 00m'),
              const SizedBox(width: 16),
              _miniMetric('Break',
                  st['break_total_human'] as String? ?? '0h 00m'),
              const SizedBox(width: 16),
              _miniMetric('Orders', '${st['orders_count'] ?? 0}'),
              const SizedBox(width: 16),
              _miniMetric('Sales',
                  'AED ${fmt.format((st['total_sales'] ?? 0).toDouble())}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _buildSummaryCard(NumberFormat fmt) {
    final st = _stats;
    final hasBreaks = ((st['break_total_seconds'] ?? 0) as num) > 0;
    final hasShift = _shifts.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('TODAY SUMMARY',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.5)),
          const SizedBox(height: 12),
          _row('Orders', '${st['orders_count'] ?? 0}'),
          _row('Total Sales',
              'AED ${fmt.format((st['total_sales'] ?? 0).toDouble())}',
              bold: true),
          const Divider(height: 24),
          _row('💵 Cash', 'AED ${fmt.format(_cashTotal)}',
              color: AppColors.success),
          _row('💳 Card', 'AED ${fmt.format(_cardTotal)}',
              color: AppColors.info),
          if (hasShift && hasBreaks) ...[
            const Divider(height: 24),
            _row('⏱ Shift Duration',
                st['duration_human'] as String? ?? '0h 00m'),
            _row('☕ Break',
                st['break_total_human'] as String? ?? '0h 00m',
                color: AppColors.warning),
            _row('✅ Worked',
                st['worked_human'] as String? ?? '0h 00m',
                bold: true),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: bold ? 14 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: color ??
                      (bold ? AppColors.textDark : AppColors.textMuted))),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                  color: color ?? AppColors.textDark)),
        ],
      ),
    );
  }

  Widget _buildOrdersGrouped(NumberFormat fmt) {
    if (_orders.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: const Column(
          children: [
            Icon(Icons.receipt_long,
                size: 48, color: AppColors.borderLight),
            SizedBox(height: 12),
            Text('No orders today',
                style: TextStyle(
                    color: AppColors.textMuted, fontSize: 14)),
          ],
        ),
      );
    }

    // Group orders by shift_id
    final byShift = <int, List<Map<String, dynamic>>>{};
    for (final o in _orders) {
      final sid = (o['shift_id'] ?? 0) as int;
      byShift.putIfAbsent(sid, () => []).add(o);
    }
    // Preserve shift order (oldest first)
    final shiftIds = byShift.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: shiftIds.map((shiftId) {
        final shiftOrders = byShift[shiftId]!;
        final shift = _shifts.firstWhere(
              (s) => s['id'] == shiftId,
          orElse: () => <String, dynamic>{},
        );
        final isOpen = shift['status'] == 'open';
        final shiftStats =
            (shift['stats'] as Map<String, dynamic>?) ?? {};

        final subtotal = shiftOrders
            .where((o) => o['status'] == 'paid')
            .fold<double>(
            0,
                (s, o) =>
            s + (double.tryParse('${o['net_total']}') ?? 0));

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: isOpen
                    ? AppColors.success.withValues(alpha: 0.4)
                    : AppColors.borderLight,
                width: isOpen ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Shift header
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isOpen
                          ? AppColors.success
                          : AppColors.textMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isOpen
                              ? 'Shift #$shiftId · Active'
                              : 'Shift #$shiftId · Closed',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isOpen
                                  ? AppColors.success
                                  : AppColors.textMuted),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${_fmtDateTime(shift['opened_at'])}'
                              '${shift['closed_at'] != null ? ' → ${_fmtDateTime(shift['closed_at'])}' : ''}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  if (!isOpen)
                    TextButton.icon(
                      onPressed: () => _printShiftSummary(shiftId),
                      icon: const Icon(Icons.print, size: 14),
                      label: const Text('Print',
                          style: TextStyle(fontSize: 11)),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        padding:
                        const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                      ),
                    ),
                ],
              ),
              if (shiftStats.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    _miniMetric('Worked',
                        shiftStats['worked_human'] as String? ?? ''),
                    const SizedBox(width: 12),
                    _miniMetric('Break',
                        shiftStats['break_total_human'] as String? ?? ''),
                    const Spacer(),
                    Text(
                      'AED ${fmt.format(subtotal)}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
              const Divider(height: 20),
              ...shiftOrders.map((o) => _buildOrderRow(o, fmt)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOrderRow(Map<String, dynamic> o, NumberFormat fmt) {
    final status = (o['status'] ?? 'paid').toString();
    final method = (o['payment_method'] ?? '').toString();
    final isPaid = status == 'paid';
    final isVoid = status == 'voided';

    Color statusColor = AppColors.success;
    String statusLabel = 'PAID';
    if (isVoid) {
      statusColor = AppColors.danger;
      statusLabel = 'VOIDED';
    } else if (status == 'held') {
      statusColor = AppColors.warning;
      statusLabel = 'OPEN';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(o['order_no'] ?? '',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(statusLabel,
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                              letterSpacing: 0.3)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatTime(o['created_at'])}'
                      '${o['order_type'] == 'dine_in' ? ' · Table ${o['table_no']}' : ' · Takeaway'}'
                      '${method.isNotEmpty ? ' · ${method.toUpperCase()}' : ''}',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            'AED ${fmt.format(double.tryParse('${o['net_total']}') ?? 0)}',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: isVoid ? AppColors.textMuted : AppColors.textDark),
          ),
        ],
      ),
    );
  }

  String _formatTime(dynamic raw) {
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return DateFormat('HH:mm').format(dt);
    } catch (_) {
      return '';
    }
  }

  String _fmtDateTime(dynamic raw) {
    return formatLocalDateTime(raw);
  }
}