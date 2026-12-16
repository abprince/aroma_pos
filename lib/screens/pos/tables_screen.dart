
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
  String? _loadError;

  String _filter = 'all';
  String _search = '';

  final TextEditingController _searchController = TextEditingController();

  // This provider is shared with PosScreen when editing a held order.
  final PosProvider _pos = PosProvider();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pos.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final res = await ApiClient().tables();

      final list = (res['tables'] as List? ?? [])
          .map(
            (t) => RestaurantTable.fromJson(
          t as Map<String, dynamic>,
        ),
      )
          .toList();

      list.sort((a, b) {
        final aNo = int.tryParse(a.tableNo);
        final bNo = int.tryParse(b.tableNo);

        if (aNo != null && bNo != null) {
          return aNo.compareTo(bNo);
        }

        return a.tableNo.compareTo(b.tableNo);
      });

      if (mounted) {
        setState(() {
          _tables = list;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString();
        });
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

  List<RestaurantTable> get _occupiedTables =>
      _tables.where((t) => t.isOccupied).toList();

  List<RestaurantTable> get _freeTables =>
      _tables.where((t) => !t.isOccupied).toList();

  List<RestaurantTable> get _myTables =>
      _tables.where((t) => t.isOccupied && t.isMine).toList();


  int? _tableNumber(String tableNo) {
    final match = RegExp(r'\d+').firstMatch(tableNo);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  List<RestaurantTable> get _visibleTables {
    final query = _search.trim().toLowerCase();

    final visible = _tables.where((table) {
      final matchesSearch = query.isEmpty ||
          table.tableNo.toLowerCase().contains(query) ||
          (table.heldOrderNo ?? '').toLowerCase().contains(query);

      final matchesFilter = switch (_filter) {
        'occupied' => table.isOccupied,
        'available' => !table.isOccupied,
        'mine' => table.isOccupied && table.isMine,
        _ => true,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    // Occupied tables first, then available tables.
    // Within each group, sort table numbers numerically.
    visible.sort((a, b) {
      // Priority 1: Occupied tables first.
      if (a.isOccupied != b.isOccupied) {
        return a.isOccupied ? -1 : 1;
      }

      // Priority 2: Numeric table order.
      final aNumber = _tableNumber(a.tableNo);
      final bNumber = _tableNumber(b.tableNo);

      if (aNumber != null && bNumber != null) {
        final numberComparison = aNumber.compareTo(bNumber);

        if (numberComparison != 0) {
          return numberComparison;
        }
      } else if (aNumber != null) {
        return -1;
      } else if (bNumber != null) {
        return 1;
      }

      // Priority 3: Alphabetical fallback.
      return a.tableNo.toLowerCase().compareTo(
        b.tableNo.toLowerCase(),
      );
    });

    return visible;
  }

  Future<void> _openAddItems(RestaurantTable table) async {
    if (!table.isMine) {
      _showMessage(
        'You can only add items to your own orders.',
        isError: true,
      );
      return;
    }

    final orderId = table.heldOrderId;

    if (orderId == null || orderId <= 0) {
      _showMessage(
        'Could not find the existing order.',
        isError: true,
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

  Future<void> _viewHeldOrder(RestaurantTable table) async {
    if (!table.isMine) {
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                color: AppColors.warning,
              ),
              SizedBox(width: 10),
              Text('Order Restricted'),
            ],
          ),
          content: Text(
            'Table ${table.tableNo} is being handled by another waiter.\n\n'
                'Order: ${table.heldOrderNo ?? "-"}\n\n'
                'Only the waiter who created this order can add items or take payment.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Understood'),
            ),
          ],
        ),
      );
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (_) => _TableDetailDialog(
        table: table,
        parseExtras: _parseExtras,
        onAddItems: () {
          Navigator.pop(context);
          _openAddItems(table);
        },
      ),
    );

    if (action == 'pay' &&
        table.heldOrderId != null &&
        mounted) {
      await _payHeldOrder(table);
    }
  }

  Future<void> _payHeldOrder(RestaurantTable table) async {
    final method = await showDialog<String>(
      context: context,
      builder: (_) => _TablePaymentDialog(
        tableNo: table.tableNo,
        amount: table.heldNetTotal ?? 0,
      ),
    );

    if (method == null) return;

    try {
      await ApiClient().orderPay(
        orderId: table.heldOrderId!,
        method: method,
        tendered: table.heldNetTotal,
        changeGiven: 0,
      );

      if (!mounted) return;

      _showMessage(
        'Table ${table.tableNo} payment completed successfully.',
        isSuccess: true,
      );

      await _load();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Payment failed: $e',
        isError: true,
      );
    }
  }

  void _showMessage(
      String message, {
        bool isError = false,
        bool isSuccess = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError
              ? AppColors.danger
              : isSuccess
              ? AppColors.success
              : AppColors.textDark,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleTables;

    return Scaffold(
      backgroundColor: AppColors.bgGray,
      appBar: AppBar(
        backgroundColor: AppColors.cardWhite,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tables',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Restaurant floor overview',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh tables',
            onPressed: _loading ? null : _load,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: AppColors.borderLight,
          ),
        ),
      ),
      body: SafeArea(
        child: _loading && _tables.isEmpty
            ? const Center(
          child: CircularProgressIndicator(
            color: AppColors.primary,
          ),
        )
            : RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _load,
          child: _loadError != null && _tables.isEmpty
              ? _buildErrorState()
              : LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
              constraints.maxWidth > 1100 ? 28.0 : 16.0;

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  20,
                  horizontalPadding,
                  28,
                ),
                children: [
                  _buildWelcomeHeader(),
                  const SizedBox(height: 20),
                  _buildOverviewCards(),
                  const SizedBox(height: 24),
                  _buildSearchAndFilters(),
                  const SizedBox(height: 18),
                  if (_loading)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: AppColors.primary,
                      backgroundColor: AppColors.primarySoft,
                    ),
                  if (visible.isEmpty)
                    _buildEmptyResults()
                  else
                    _buildTableGrid(visible),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Floor overview',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${_tables.length} tables configured · ${_myTables.length} active with you',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 8,
                color: AppColors.success,
              ),
              SizedBox(width: 7),
              Text(
                'LIVE STATUS',
                style: TextStyle(
                  color: AppColors.success,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 900
            ? 4
            : width >= 520
            ? 2
            : 2;

        final spacing = 10.0;
        final cardWidth =
            (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            SizedBox(
              width: cardWidth,
              child: _statCard(
                title: 'Total Tables',
                value: '${_tables.length}',
                subtitle: 'Configured tables',
                icon: Icons.table_restaurant_rounded,
                color: AppColors.primary,
                tint: AppColors.primarySoft,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _statCard(
                title: 'Occupied',
                value: '${_occupiedTables.length}',
                subtitle: 'Currently in use',
                icon: Icons.people_alt_rounded,
                color: AppColors.danger,
                tint: AppColors.dangerSoft,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _statCard(
                title: 'Available',
                value: '${_freeTables.length}',
                subtitle: 'Ready for guests',
                icon: Icons.event_available_rounded,
                color: AppColors.success,
                tint: AppColors.successSoft,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _statCard(
                title: 'My Tables',
                value: '${_myTables.length}',
                subtitle: 'Orders assigned to you',
                icon: Icons.person_pin_circle_rounded,
                color: AppColors.info,
                tint: AppColors.infoSoft,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color tint,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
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
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Find a table',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() => _search = value);
          },
          decoration: InputDecoration(
            hintText: 'Search table number or order number...',
            hintStyle: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.textMuted,
              size: 21,
            ),
            suffixIcon: _search.isNotEmpty
                ? IconButton(
              onPressed: () {
                _searchController.clear();
                setState(() => _search = '');
              },
              icon: const Icon(Icons.close_rounded),
            )
                : null,
            filled: true,
            fillColor: AppColors.cardWhite,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.borderLight,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.borderLight,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 13),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('All tables', 'all', _tables.length),
              const SizedBox(width: 8),
              _filterChip(
                'Occupied',
                'occupied',
                _occupiedTables.length,
              ),
              const SizedBox(width: 8),
              _filterChip(
                'Available',
                'available',
                _freeTables.length,
              ),
              const SizedBox(width: 8),
              _filterChip(
                'My tables',
                'mine',
                _myTables.length,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String value, int count) {
    final selected = _filter == value;

    return Material(
      color: selected ? AppColors.primary : AppColors.cardWhite,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.borderLight,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textDark,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.18)
                      : AppColors.bgGray,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableGrid(List<RestaurantTable> tables) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1250
            ? 4
            : width >= 850
            ? 3
            : width >= 540
            ? 2
            : 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Restaurant tables',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '${tables.length} shown',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tables.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 154,
              ),
              itemBuilder: (context, index) {
                return _tableCard(tables[index]);
              },
            ),
          ],
        );
      },
    );
  }

  Widget _tableCard(RestaurantTable table) {
    final occupied = table.isOccupied;
    final restricted = occupied && !table.isMine;

    final accent = restricted
        ? AppColors.warning
        : occupied
        ? AppColors.danger
        : AppColors.success;

    final tint = restricted
        ? AppColors.warningSoft
        : occupied
        ? AppColors.dangerSoft
        : AppColors.successSoft;

    final status = restricted
        ? 'OTHER WAITER'
        : occupied
        ? 'OCCUPIED'
        : 'AVAILABLE';

    return Material(
      color: AppColors.cardWhite,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: occupied ? () => _viewHeldOrder(table) : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: occupied
                  ? accent.withValues(alpha: 0.35)
                  : AppColors.borderLight,
              width: occupied ? 1.3 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: restricted
                          ? Icon(
                        Icons.lock_outline_rounded,
                        color: accent,
                        size: 21,
                      )
                          : Text(
                        table.tableNo,
                        style: TextStyle(
                          color: accent,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Table ${table.tableNo}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${table.capacity} seats',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: accent,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.25,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Divider(
                height: 1,
                color: AppColors.borderLight.withValues(alpha: 0.9),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: occupied
                        ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          table.heldOrderNo ?? 'Active order',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'AED ${(table.heldNetTotal ?? 0).toStringAsFixed(2)}',
                          style: TextStyle(
                            color: accent,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    )
                        : const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ready for guests',
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'No active order',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (occupied)
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        restricted
                            ? Icons.lock_rounded
                            : Icons.arrow_forward_rounded,
                        color: accent,
                        size: 16,
                      ),
                    )
                  else
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: accent,
                      size: 20,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyResults() {
    final searching = _search.trim().isNotEmpty ||
        _filter != 'all';

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 44,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          Icon(
            searching
                ? Icons.search_off_rounded
                : Icons.table_restaurant_outlined,
            color: AppColors.textMuted,
            size: 42,
          ),
          const SizedBox(height: 13),
          Text(
            searching ? 'No matching tables' : 'No tables configured',
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            searching
                ? 'Try another search or change the selected filter.'
                : 'Tables will appear here once they are configured.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (searching) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _search = '';
                  _filter = 'all';
                });
              },
              child: const Text('Clear filters'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(30),
      children: [
        const SizedBox(height: 90),
        const Icon(
          Icons.cloud_off_rounded,
          color: AppColors.danger,
          size: 48,
        ),
        const SizedBox(height: 16),
        const Text(
          'Could not load tables',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textDark,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _loadError ?? 'Please check your connection and try again.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: ElevatedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// TABLE ORDER DETAILS
// ============================================================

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
    final total = table.heldNetTotal ?? 0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(context),
              Flexible(
                child: table.items.isEmpty
                    ? _buildNoItems()
                    : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: table.items.length,
                  separatorBuilder: (_, __) =>
                  const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return _buildOrderItem(
                      table.items[index],
                      fmt,
                    );
                  },
                ),
              ),
              _buildFooter(context, fmt, total),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 17, 12, 17),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primaryLight,
          ],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.17),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.table_restaurant_rounded,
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
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Order ${table.heldOrderNo ?? "-"} · ${table.capacity} seats',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoItems() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(35),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              color: AppColors.textMuted,
              size: 40,
            ),
            SizedBox(height: 12),
            Text(
              'No items in this order',
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderItem(dynamic item, NumberFormat fmt) {
    final extras = parseExtras(item.extrasJson);
    final hasNotes = item.notes != null &&
        item.notes!.toString().trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(13),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                  '${item.qty}×',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.productName,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'AED ${fmt.format(item.lineTotal)}',
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          if (extras.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Column(
                children: extras.map((extra) {
                  final name = extra['name']?.toString() ?? '';
                  final price =
                      double.tryParse('${extra['price']}') ?? 0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          size: 13,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (price > 0)
                          Text(
                            '+ AED ${price.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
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
          if (hasNotes) ...[
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.sticky_note_2_outlined,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.notes.toString(),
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
        ],
      ),
    );
  }

  Widget _buildFooter(
      BuildContext context,
      NumberFormat fmt,
      double total,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.cardWhite,
        border: Border(
          top: BorderSide(
            color: AppColors.borderLight,
          ),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 15,
            ),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL PAYABLE',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Including VAT',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'AED ${fmt.format(total)}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (table.isMine) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onAddItems,
                icon: const Icon(
                  Icons.add_shopping_cart_rounded,
                  size: 18,
                ),
                label: const Text(
                  'Add Items to Order',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(
                    color: AppColors.primary,
                  ),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppColors.textDark,
                    side: const BorderSide(
                      color: AppColors.borderLight,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (table.isMine) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context, 'pay'),
                    icon: const Icon(
                      Icons.payments_rounded,
                      size: 18,
                    ),
                    label: const Text(
                      'Take Payment',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// TABLE PAYMENT DIALOG
// ============================================================

class _TablePaymentDialog extends StatelessWidget {
  final String tableNo;
  final double amount;

  const _TablePaymentDialog({
    required this.tableNo,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.successSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.point_of_sale_rounded,
                  color: AppColors.success,
                  size: 27,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Collect Payment',
                style: TextStyle(
                  color: AppColors.textDark,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Table $tableNo',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 19),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 17,
                  horizontal: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  children: [
                    const Text(
                      'AMOUNT TO COLLECT',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'AED ${amount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Select payment method',
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: _paymentMethodButton(
                      context,
                      label: 'Cash',
                      icon: Icons.payments_rounded,
                      method: 'cash',
                      color: AppColors.success,
                      tint: AppColors.successSoft,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _paymentMethodButton(
                      context,
                      label: 'Card',
                      icon: Icons.credit_card_rounded,
                      method: 'card',
                      color: AppColors.primary,
                      tint: AppColors.primarySoft,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paymentMethodButton(
      BuildContext context, {
        required String label,
        required IconData icon,
        required String method,
        required Color color,
        required Color tint,
      }) {
    return Material(
      color: tint,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: () => Navigator.pop(context, method),
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 17,
            horizontal: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: color.withValues(alpha: 0.20),
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: color,
                size: 25,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
