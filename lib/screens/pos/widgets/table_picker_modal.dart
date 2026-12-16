import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../models/table.dart';

class TablePickerModal extends StatelessWidget {
  final List<RestaurantTable> tables;
  final bool loading;

  const TablePickerModal({
    super.key,
    required this.tables,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Select a Table',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('Choose an available table',
                  style:
                  TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: loading
                      ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                      : tables.isEmpty
                      ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No tables configured',
                        textAlign: TextAlign.center),
                  )
                      : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.1,
                    ),
                    itemCount: tables.length,
                    itemBuilder: (_, i) {
                      final t = tables[i];
                      final occupied = t.isOccupied;
                      return InkWell(
                        onTap: occupied
                            ? () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                  'Table ${t.tableNo} is occupied'),
                              backgroundColor:
                              AppColors.danger,
                            ),
                          );
                        }
                            : () => Navigator.pop(context, t),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: occupied
                                ? AppColors.dangerSoft
                                : AppColors.successSoft,
                            border: Border.all(
                              color: occupied
                                  ? AppColors.danger
                                  : AppColors.success,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisAlignment:
                              MainAxisAlignment.center,
                              children: [
                                Text(
                                  t.tableNo,
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  '${t.capacity} seats',
                                  style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 10),
                                ),
                                Text(
                                  occupied
                                      ? 'AED ${t.heldNetTotal?.toStringAsFixed(0) ?? ""}'
                                      : 'Free',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: occupied
                                        ? AppColors.danger
                                        : AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}