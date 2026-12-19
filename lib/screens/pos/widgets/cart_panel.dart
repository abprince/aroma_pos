import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../config/theme.dart';
import '../../../models/cart_item.dart';
import '../../../providers/pos_provider.dart';

class CartPanel extends StatelessWidget {
  final List<CartItem> cart;
  final double itemsTotal;
  final double subTotal;
  final double vatAmount;
  final double netTotal;
  final double discount;

  final VoidCallback onClear;
  final void Function(String lineKey, int delta) onQtyChange;
  final void Function(String lineKey) onRemove;
  final VoidCallback onDiscount;
  final VoidCallback onCheckout;

  final String checkoutLabel;

  const CartPanel({
    super.key,
    required this.cart,
    required this.itemsTotal,
    required this.subTotal,
    required this.vatAmount,
    required this.netTotal,
    required this.discount,
    required this.onClear,
    required this.onQtyChange,
    required this.onRemove,
    required this.onDiscount,
    required this.onCheckout,
    this.checkoutLabel = 'PROCEED TO CHECKOUT',
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');

    final totalQty = cart.fold<int>(
      0,
          (sum, item) => sum + item.qty,
    );

    return Container(
      width: 400,
      decoration: const BoxDecoration(
        color: AppColors.bgGray,
        border: Border(
          left: BorderSide(
            color: AppColors.borderLight,
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          _buildHeader(totalQty),

          Expanded(
            child: cart.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                13,
                14,
                13,
                16,
              ),
              itemCount: cart.length,
              separatorBuilder: (_, __) =>
              const SizedBox(height: 10),
              itemBuilder: (context, index) {
                return _buildCartLine(
                  context,
                  cart[index],
                  fmt,
                );
              },
            ),
          ),

          _buildSummary(fmt),
        ],
      ),
    );
  }

  Widget _buildHeader(int totalQty) {
    return Container(
      padding: const EdgeInsets.fromLTRB(17, 17, 14, 17),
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
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current Order',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  '$totalQty ${totalQty == 1 ? 'item' : 'items'} · '
                      '${cart.length} '
                      '${cart.length == 1 ? 'product' : 'products'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          if (totalQty > 0)
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 16,
              ),
              label: const Text('Clear'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor:
                Colors.white.withValues(alpha: 0.14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCartLine(
      BuildContext context,
      CartItem item,
      NumberFormat fmt,
      ) {
    final hasVariant = item.variantName != null &&
        item.variantName!.isNotEmpty;

    final notes = item.notes?.trim() ?? '';
    final hasNotes = notes.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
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
                child: Text(
                  item.productName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    height: 1.35,
                    color: AppColors.textDark,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              _removeButton(item.lineKey),
            ],
          ),

          if (hasVariant) ...[
            const SizedBox(height: 7),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                item.variantName!,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],

          if (item.extras.isNotEmpty) ...[
            const SizedBox(height: 9),

            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.warningSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: item.extras.map((extra) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 13,
                          color: AppColors.warning,
                        ),

                        const SizedBox(width: 6),

                        Expanded(
                          child: Text(
                            extra.name,
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),

                        if (extra.price > 0)
                          Text(
                            '+ AED ${fmt.format(extra.price)}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          // Preparation instructions.
          const SizedBox(height: 9),

          _buildKitchenNotes(
            context,
            item,
            notes,
            hasNotes,
          ),

          const SizedBox(height: 12),

          const Divider(
            height: 1,
            color: AppColors.borderLight,
          ),

          const SizedBox(height: 11),

          Row(
            children: [
              _qtyBtn(
                Icons.remove_rounded,
                    () => onQtyChange(item.lineKey, -1),
              ),

              Container(
                constraints: const BoxConstraints(minWidth: 42),
                alignment: Alignment.center,
                child: Text(
                  '${item.qty}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),

              _qtyBtn(
                Icons.add_rounded,
                    () => onQtyChange(item.lineKey, 1),
                filled: true,
              ),

              const Spacer(),

              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (item.extras.isNotEmpty)
                      const Text(
                        'Including extras',
                        style: TextStyle(
                          fontSize: 9,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        'AED ${fmt.format(item.lineTotal)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKitchenNotes(
      BuildContext context,
      CartItem item,
      String notes,
      bool hasNotes,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: hasNotes
            ? AppColors.warningSoft.withValues(alpha: 0.48)
            : AppColors.bgGray,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasNotes
              ? AppColors.warning.withValues(alpha: 0.25)
              : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 15,
                color: hasNotes
                    ? AppColors.warning
                    : AppColors.textMuted,
              ),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  hasNotes
                      ? 'PREPARATION INSTRUCTIONS'
                      : 'KITCHEN INSTRUCTIONS',
                  style: TextStyle(
                    color: hasNotes
                        ? AppColors.warning
                        : AppColors.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.45,
                  ),
                ),
              ),

              InkWell(
                onTap: () => _editKitchenNotes(context, item),
                borderRadius: BorderRadius.circular(7),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        hasNotes
                            ? Icons.edit_rounded
                            : Icons.add_rounded,
                        size: 13,
                        color: AppColors.primary,
                      ),

                      const SizedBox(width: 3),

                      Text(
                        hasNotes ? 'Edit' : 'Add',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (hasNotes) ...[
            const SizedBox(height: 7),

            Text(
              notes,
              style: const TextStyle(
                color: AppColors.textDark,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.45,
              ),
            ),
          ] else ...[
            const SizedBox(height: 3),

            const Text(
              'No special preparation instructions',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editKitchenNotes(
      BuildContext context,
      CartItem item,
      ) async {
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _KitchenNotesDialog(
        productName: item.productName,
        initialNotes: item.notes ?? '',
      ),
    );

    if (result == null || !context.mounted) {
      return;
    }

    context.read<PosProvider>().updateItemNotes(
      item.lineKey,
      result,
    );
  }

  Widget _removeButton(String lineKey) {
    return Material(
      color: AppColors.dangerSoft.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: () => onRemove(lineKey),
        borderRadius: BorderRadius.circular(9),
        child: const SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            Icons.delete_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.borderLight,
                  width: 1.5,
                ),
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 36,
                color: AppColors.textMuted,
              ),
            ),

            const SizedBox(height: 17),

            const Text(
              'Your order is empty',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 7),

            const Text(
              'Choose products from the menu to start an order.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(NumberFormat fmt) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        border: const Border(
          top: BorderSide(
            color: AppColors.borderLight,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          _totalRow(
            'Subtotal',
            'AED ${fmt.format(subTotal)}',
          ),

          if (discount > 0) ...[
            const SizedBox(height: 7),

            _totalRow(
              'Discount',
              '- AED ${fmt.format(discount)}',
              color: AppColors.danger,
            ),
          ],

          const SizedBox(height: 7),

          _totalRow(
            'VAT (5%)',
            'AED ${fmt.format(vatAmount)}',
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppColors.primary,
                  AppColors.primaryLight,
                ],
              ),
              borderRadius: BorderRadius.circular(14),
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
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),

                      SizedBox(height: 5),

                      Text(
                        'Including VAT',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),

                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      'AED ${fmt.format(netTotal)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: cart.isEmpty ? null : onDiscount,
              icon: const Icon(
                Icons.sell_outlined,
                size: 17,
              ),
              label: const Text(
                'Apply Discount',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(45),
                foregroundColor: AppColors.primary,
                side: const BorderSide(
                  color: AppColors.primary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 9),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: cart.isEmpty ? null : onCheckout,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(55),
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.borderLight,
                foregroundColor: Colors.white,
                disabledForegroundColor: AppColors.textMuted,
                elevation: cart.isEmpty ? 0 : 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    checkoutLabel == 'PROCEED TO CHECKOUT'
                        ? Icons.lock_outline_rounded
                        : Icons.add_shopping_cart_rounded,
                    size: 19,
                  ),

                  const SizedBox(width: 9),

                  Flexible(
                    child: Text(
                      checkoutLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.25,
                      ),
                    ),
                  ),

                  const SizedBox(width: 7),

                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _qtyBtn(
      IconData icon,
      VoidCallback onTap, {
        bool filled = false,
      }) {
    return Material(
      color: filled ? AppColors.primary : AppColors.bgGray,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            border: Border.all(
              color: filled
                  ? AppColors.primary
                  : AppColors.borderLight,
            ),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            icon,
            size: 18,
            color: filled
                ? Colors.white
                : AppColors.textDark,
          ),
        ),
      ),
    );
  }

  Widget _totalRow(
      String label,
      String value, {
        Color? color,
      }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: color ?? AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: color ?? AppColors.textDark,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Kitchen preparation instructions dialog
// -----------------------------------------------------------------------------

class _KitchenNotesDialog extends StatefulWidget {
  final String productName;
  final String initialNotes;

  const _KitchenNotesDialog({
    required this.productName,
    required this.initialNotes,
  });

  @override
  State<_KitchenNotesDialog> createState() =>
      _KitchenNotesDialogState();
}

class _KitchenNotesDialogState extends State<_KitchenNotesDialog> {
  static const List<String> _quickInstructions = [
    'No cheese',
    'No tomato',
    'No onion',
    'No lettuce',
    'Less salt',
    'No salt',
    'Extra spicy',
    'Double spicy',
    'Well done',
    'Sauce on side',
  ];

  final TextEditingController _customController =
  TextEditingController();

  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();

    _loadInitialNotes();
  }

  void _loadInitialNotes() {
    final original = widget.initialNotes.trim();

    if (original.isEmpty) return;

    final parts = original
        .split(RegExp(r'[,;\n]+'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();

    final customParts = <String>[];

    for (final part in parts) {
      final matched = _quickInstructions.cast<String?>().firstWhere(
            (preset) =>
        preset != null &&
            preset.toLowerCase() == part.toLowerCase(),
        orElse: () => null,
      );

      if (matched != null) {
        _selected.add(matched);
      } else {
        customParts.add(part);
      }
    }

    _customController.text = customParts.join(', ');
  }

  @override
  void dispose() {
    _customController.dispose();

    super.dispose();
  }

  void _toggleInstruction(String instruction) {
    setState(() {
      if (_selected.contains(instruction)) {
        _selected.remove(instruction);
      } else {
        _selected.add(instruction);
      }
    });
  }

  void _save() {
    final instructions = <String>[];

    // Preserve the display order of the quick instruction chips.
    for (final preset in _quickInstructions) {
      if (_selected.contains(preset)) {
        instructions.add(preset);
      }
    }

    final customText = _customController.text.trim();

    if (customText.isNotEmpty) {
      instructions.add(customText);
    }

    Navigator.pop(
      context,
      instructions.join(', '),
    );
  }

  void _clear() {
    Navigator.pop(context, '');
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 24,
      ),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppColors.borderLight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.13),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.restaurant_menu_rounded,
                      color: AppColors.warning,
                      size: 22,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Kitchen Instructions',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 3),

                        Text(
                          widget.productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 19),

              const Text(
                'QUICK INSTRUCTIONS',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),

              const SizedBox(height: 10),

              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _quickInstructions.map((instruction) {
                          final selected =
                          _selected.contains(instruction);

                          return FilterChip(
                            label: Text(instruction),
                            selected: selected,
                            onSelected: (_) =>
                                _toggleInstruction(instruction),
                            showCheckmark: true,
                            checkmarkColor: Colors.white,
                            backgroundColor: AppColors.bgGray,
                            selectedColor: AppColors.primary,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.borderLight,
                            ),
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppColors.textDark,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 5,
                            ),
                            materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 21),

                      const Text(
                        'CUSTOM INSTRUCTION',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),

                      const SizedBox(height: 9),

                      TextField(
                        controller: _customController,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization:
                        TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText:
                          'Example: Cut sandwich in half, sauce on the side...',
                          hintStyle: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                          filled: true,
                          fillColor: AppColors.bgGray,
                          contentPadding: const EdgeInsets.all(13),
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

                      const SizedBox(height: 12),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft.withValues(
                            alpha: 0.55,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.info,
                              size: 16,
                            ),

                            SizedBox(width: 8),

                            Expanded(
                              child: Text(
                                'These are preparation instructions only. '
                                    'They do not add to the item price.',
                                style: TextStyle(
                                  color: AppColors.textDark,
                                  fontSize: 10.5,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 17),

              Row(
                children: [
                  if (widget.initialNotes.trim().isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _clear,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                        ),
                        label: const Text('Clear'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 47),
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(
                            color: AppColors.danger,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),

                  if (widget.initialNotes.trim().isNotEmpty)
                    const SizedBox(width: 9),

                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _save,
                      icon: const Icon(
                        Icons.check_rounded,
                        size: 18,
                      ),
                      label: const Text(
                        'Save Instructions',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 47),
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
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