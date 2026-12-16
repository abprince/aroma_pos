import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/theme.dart';
import '../../models/staff_detail.dart';
import '../../services/manager_service.dart';
import '../../utils/role_utils.dart';
import '../../utils/time_utils.dart';
import '../../widgets/user_avatar.dart';

class StaffDetailScreen extends StatefulWidget {
  final int userId;
  const StaffDetailScreen({super.key, required this.userId});

  @override
  State<StaffDetailScreen> createState() => _StaffDetailScreenState();
}

class _StaffDetailScreenState extends State<StaffDetailScreen> {
  final ManagerService _service = ManagerService();
  StaffDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await _service.fetchStaffDetail(widget.userId);
      if (mounted) setState(() => _detail = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgGray,
      appBar: AppBar(
        title: Text(_detail?.staff.fullName ?? 'Staff'),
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
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final d = _detail!;
    final s = d.staff;
    final fmt = NumberFormat('#,##0.00');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── Header card ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  UserAvatar(
                    imageUrl: s.avatarUrl,
                    name: s.fullName,
                    size: 64,
                    backgroundColor: AppColors.primarySoft,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.fullName.isEmpty ? s.username : s.fullName,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${RoleUtils.displayName(s.role)} · ${s.employeeUid ?? ''}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12),
                        ),
                        if (s.phone != null && s.phone!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            '📞 ${s.phone}',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                        if (s.dateOfJoining != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Joined ${_fmtDate(s.dateOfJoining)}',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _metric('Orders', '${s.todayOrders}')),
                  Container(width: 1, height: 32, color: AppColors.borderLight),
                  Expanded(child: _metric('Sales', 'AED ${fmt.format(s.todaySales)}')),
                  Container(width: 1, height: 32, color: AppColors.borderLight),
                  Expanded(child: _metric('Worked', s.todayWorkedHuman)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── Current shift ──
        if (s.currentShiftId != null) ...[
          _sectionCard(
            title: s.currentlyOnBreak ? 'Current Shift · On Break' : 'Current Shift · Active',
            titleColor: s.currentlyOnBreak ? AppColors.warning : AppColors.success,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Started ${_fmtDateTime(s.shiftOpenedAt)}',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'Break: ${s.todayBreakHuman}',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else ...[
          _sectionCard(
            title: 'Current Shift',
            titleColor: AppColors.textMuted,
            child: const Text(
              'No active shift right now',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── Last 7 days ──
        if (d.last7Days.isNotEmpty) ...[
          _sectionCard(
            title: 'Last 7 Days',
            child: Column(
              children: d.last7Days.map((day) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(_fmtDate(day.date),
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                      Expanded(
                        child: Text(
                          '${day.workedHuman} · ${day.orders} orders',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12),
                        ),
                      ),
                      Text(
                        'AED ${fmt.format(day.sales)}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── Recent orders ──
        if (d.recentOrders.isNotEmpty) ...[
          _sectionCard(
            title: 'Recent Orders',
            child: Column(
              children: d.recentOrders.map((o) {
                final isPaid = (o['status'] ?? '') == 'paid';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o['order_no']?.toString() ?? '',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700),
                            ),
                            Text(
                              _fmtDateTime(o['paid_at'] ?? o['created_at']),
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'AED ${fmt.format(double.tryParse('${o['net_total']}') ?? 0)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isPaid
                              ? AppColors.textDark
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required Widget child,
    Color? titleColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: titleColor ?? AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.danger),
            const SizedBox(height: 12),
            Text('Failed to load: $_error', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  String _fmtDate(dynamic raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw.toString());
      return DateFormat('dd MMM').format(dt);
    } catch (_) {
      return raw.toString();
    }
  }

  String _fmtDateTime(dynamic raw) => formatLocalDateTime(raw);
}