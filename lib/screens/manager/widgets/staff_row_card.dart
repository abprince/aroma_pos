import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/staff_summary.dart';
import '../../../utils/role_utils.dart';
import '../../../widgets/user_avatar.dart';

class StaffRowCard extends StatelessWidget {
  final StaffSummary staff;
  final VoidCallback onTap;

  const StaffRowCard({super.key, required this.staff, required this.onTap});

  Color get _statusColor {
    switch (staff.status) {
      case 'on_shift':  return AppColors.success;
      case 'on_break':  return AppColors.warning;
      default:          return AppColors.textMuted;
    }
  }

  String get _statusLabel {
    switch (staff.status) {
      case 'on_shift':  return 'On shift · ${staff.todayWorkedHuman}';
      case 'on_break':  return 'On break · ${staff.todayWorkedHuman} worked';
      default:          return 'Off shift';
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Stack(
                children: [
                  UserAvatar(
                    imageUrl: staff.avatarUrl,
                    name: staff.fullName,
                    size: 48,
                    backgroundColor: AppColors.primarySoft,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: _statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            staff.fullName.isEmpty ? staff.username : staff.fullName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          RoleUtils.displayName(staff.role),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _statusLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: _statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (staff.status != 'off_shift') ...[
                      const SizedBox(height: 4),
                      Text(
                        '${staff.todayOrders} orders · AED ${fmt.format(staff.todaySales)}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios,
                  size: 12, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}