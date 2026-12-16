
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../models/table.dart';
import '../../providers/pos_provider.dart';
import '../../services/api_client.dart';
import '../pos/pos_screen.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  List<RestaurantTable> _tables = [];
  bool _loading = true;

  // TablesScreen owns this provider and shares it with PosScreen.
  final PosProvider _pos = PosProvider();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;

    setState(() => _loading = true);

    try {
      final res = await ApiClient().tables();

      final list = (res['tables'] as List? ?? [])
          .map((t) => RestaurantTable.fromJson(
        t as Map<String, dynamic>,
      ))
          .toList();

      if (mounted) {
        setState(() => _tables = list);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _tables = []);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<Map<String, dynamic>> _parseExtras(dynamic raw) {
    if (raw == null) return [];

    try {
      final List<dynamic> arr = raw is String
          ? (jsonDecode(raw) as List<dynamic>)
          : (raw as List<dynamic>);

      return arr
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
    } catch (_) {
      return [];
    }
  }

  // Open POS in add-items mode for an existing held order.
  Future<void> _openAddItems(RestaurantTable table) async {
    if (!table.isMine) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You can only add items to your own orders.',
          ),
        ),
      );
      return;
    }

    final orderId = table.heldOrderId;

    if (orderId == null || orderId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not find the existing order.'),
        ),
      );
      return;
    }

    _pos.beginHeldOrderEdit(
      orderId: orderId,
      tableNo: table.tableNo,
    );

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PosScreen(provider: _pos),
      ),
    );

    if (!mounted) return;

    await _load();
  }

  Future<void> _viewHeldOrder(RestaurantTable t) async {
    if (!t.isMine) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Cannot Access'),
          content: Text(
            'Table ${t.tableNo} is being handled by another waiter.\n\n'
                'Order: ${t.heldOrderNo}\n'
                'Only the waiter who created this order can take payment.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _TableDetailDialog(
        table: t,
        parseExtras: _parseExtras,
        onAddItems: () {
          Navigator.of(dialogContext).pop();
          _openAddItems(t);
        },
      ),
    );

    if (action == 'pay' &&
        t.heldOrderId != null &&
        mounted) {
      await _payHeldOrder(t);
    }
  }

  Future<void> _payHeldOrder(RestaurantTable t) async {
    final method = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Payment Method'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'cash'),
            child: const Text('💵 Cash'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'card'),
            child: const Text('💳 Card'),
          ),
        ],
      ),
    );

    if (method == null) return;

    try {
      await ApiClient().orderPay(
        orderId: t.heldOrderId!,
        method: method,
        tendered: t.heldNetTotal,
        changeGiven: 0,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Table ${t.tableNo} paid'),
          backgroundColor: AppColors.success,
        ),
      );

      await _load();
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

  @override
  Widget build(BuildContext context) {
    final occupied = _tables.where((t) => t.isOccupied).toList();
    final free = _tables.where((t) => !t.isOccupied).toList();

    return Scaffold(
      backgroundColor: AppColors.bgGray,
      appBar: AppBar(
        title: const Text('Tables'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
          child: CircularProgressIndicator(),
        )
            : RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (occupied.isNotEmpty) ...[
                _sectionHeader(
                  'OCCUPIED (${occupied.length})',
                  AppColors.danger,
                ),
                const SizedBox(height: 10),
                ...occupied.map((t) => _tableCard(t, true)),
                const SizedBox(height: 20),
              ],
              if (free.isNotEmpty) ...[
                _sectionHeader(
                  'FREE (${free.length})',
                  AppColors.success,
                ),
                const SizedBox(height: 10),
                ...free.map((t) => _tableCard(t, false)),
              ],
              if (_tables.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Text('No tables configured'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String text, Color color) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _tableCard(RestaurantTable t, bool occupied) {
    final restricted = occupied && !t.isMine;

    final accent = restricted
        ? AppColors.warning
        : occupied
        ? AppColors.danger
        : AppColors.success;

    final bgTint = restricted
        ? AppColors.warningSoft
        : occupied
        ? AppColors.dangerSoft
        : AppColors.successSoft;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: AppColors.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: accent.withValues(alpha: 0.35),
          width: occupied ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: occupied ? () => _viewHeldOrder(t) : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: bgTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: restricted
                      ? const Icon(
                    Icons.lock,
                    color: AppColors.warning,
                    size: 22,
                  )
                      : Text(
                    t.tableNo,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Table ${t.tableNo}',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      restricted
                          ? 'Handled by another waiter'
                          : occupied
                          ? 'Order ${t.heldOrderNo} · ${t.capacity} seats'
                          : 'Free · ${t.capacity} seats',
                      style: TextStyle(
                        color: restricted
                            ? AppColors.warning
                            : AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: restricted
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              if (occupied)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'AED ${t.heldNetTotal?.toStringAsFixed(2) ?? "0.00"}',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Icon(
                      restricted
                          ? Icons.lock_outline
                          : Icons.arrow_forward_ios,
                      size: 12,
                      color: accent,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// Table detail dialog
// ═══════════════════════════════════════════════════════════

class _TableDetailDialog extends StatelessWidget {
  final RestaurantTable table;
  final List<Map<String, dynamic>> Function(dynamic) parseExtras;
  final VoidCallback onAddItems;

  const _TableDetailDialog({
    required this.table,
    required this.parseExtras,
    required this.onAddItems,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 40,
      ),
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: 480,
          maxHeight: 720,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.primaryLight,
                  ],
                ),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.table_restaurant,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Table ${table.tableNo}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Order ${table.heldOrderNo ?? "-"}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            // Items list
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (table.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          'No items',
                          style: TextStyle(
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    else
                      ...table.items.map((it) {
                        final extras = parseExtras(it.extrasJson);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.borderLight,
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${it.qty}×',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      it.productName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'AED ${fmt.format(it.lineTotal)}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),

                              // Extras
                              if (extras.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 40,
                                    top: 6,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: extras.map((ex) {
                                      final name =
                                          ex['name']?.toString() ?? '';

                                      final price =
                                          double.tryParse(
                                            '${ex['price']}',
                                          ) ??
                                              0;

                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          top: 2,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.add,
                                              size: 12,
                                              color: AppColors.warning,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                name,
                                                style: const TextStyle(
                                                  color: AppColors.warning,
                                                  fontSize: 11.5,
                                                  fontWeight:
                                                  FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (price > 0)
                                              Text(
                                                '+ AED ${price.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                  color: AppColors.textMuted,
                                                  fontSize: 11,
                                                  fontWeight:
                                                  FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),

                              // Notes
                              if (it.notes != null &&
                                  it.notes!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 40,
                                    top: 6,
                                  ),
                                  child: Text(
                                    '📝 ${it.notes}',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),

            // Total and actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
                border: Border(
                  top: BorderSide(
                    color: AppColors.borderLight,
                    width: 1.5,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.success,
                          Color(0xFF047857),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'TOTAL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'AED ${table.heldNetTotal?.toStringAsFixed(2) ?? "0.00"}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Add Items button — only for the owning waiter.
                  if (table.isMine) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onAddItems,
                        icon: const Icon(
                          Icons.add_shopping_cart_rounded,
                        ),
                        label: const Text(
                          'Add Items',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(
                            color: AppColors.primary,
                          ),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Existing Close and Take Payment actions.
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(context, 'pay'),
                          icon: const Icon(
                            Icons.payment,
                            size: 18,
                          ),
                          label: const Text(
                            'Take Payment',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            backgroundColor: AppColors.success,
                          ),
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
    );
  }
}
