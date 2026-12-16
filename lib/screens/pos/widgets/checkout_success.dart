import 'package:flutter/material.dart';
import '../../../config/theme.dart';

class CheckoutSuccessDialog extends StatelessWidget {
  final String orderNo;
  final double total;
  final String method;

  const CheckoutSuccessDialog({
    super.key,
    required this.orderNo,
    required this.total,
    required this.method,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.successSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle,
                  color: AppColors.success, size: 48),
            ),
            const SizedBox(height: 16),
            const Text('Payment Complete',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Order $orderNo',
                style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 12),
            Text('AED ${total.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('via ${method.toUpperCase()}',
                style: const TextStyle(
                    color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}