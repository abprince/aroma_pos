import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../models/cart_item.dart';
import '../../../models/menu.dart';

class CombinedPickerResult {
  final int? variantId;
  final String? variantName;
  final double basePrice;
  final List<CartExtra> extras;

  CombinedPickerResult({
    this.variantId,
    this.variantName,
    required this.basePrice,
    required this.extras,
  });
}

class CombinedPickerModal extends StatefulWidget {
  final Product product;
  const CombinedPickerModal({super.key, required this.product});

  @override
  State<CombinedPickerModal> createState() => _CombinedPickerModalState();
}

class _CombinedPickerModalState extends State<CombinedPickerModal> {
  Variant? _selectedVariant;
  final Set<int> _selectedExtras = {};

  @override
  void initState() {
    super.initState();
    if (widget.product.variants.isNotEmpty) {
      _selectedVariant = widget.product.variants.firstWhere(
            (v) => v.isDefault,
        orElse: () => widget.product.variants.first,
      );
    }
  }

  double get _basePrice =>
      _selectedVariant?.price ?? widget.product.price;

  double get _extrasTotal {
    double sum = 0;
    for (final group in widget.product.extras) {
      for (final item in group.items) {
        if (_selectedExtras.contains(item.id)) sum += item.price;
      }
    }
    return sum;
  }

  double get _total => _basePrice + _extrasTotal;

  List<CartExtra> get _extrasList {
    final out = <CartExtra>[];
    for (final group in widget.product.extras) {
      for (final item in group.items) {
        if (_selectedExtras.contains(item.id)) {
          out.add(CartExtra(name: item.name, price: item.price));
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final hasVariants = p.variants.isNotEmpty;
    final hasExtras = p.extras.isNotEmpty;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ─── Header ───
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasVariants || hasExtras
                              ? 'Choose your options'
                              : 'Add to cart',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),

            // ─── Scrollable content ───
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── Variants section ───
                    if (hasVariants) ...[
                      const _SectionLabel('Size / Type'),
                      const SizedBox(height: 8),
                      ...p.variants.map((v) => _buildVariantTile(v)),
                      const SizedBox(height: 20),
                    ],

                    // ─── Extras section ───
                    if (hasExtras) ...[
                      const _SectionLabel('Extras'),
                      const SizedBox(height: 8),
                      ...p.extras.map((group) => _buildExtrasGroup(group)),
                    ],
                  ],
                ),
              ),
            ),

            // ─── Footer — total + add button ───
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.bgGray,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
                border: Border(
                  top: BorderSide(color: AppColors.borderLight, width: 2),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Item Total',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          )),
                      Text(
                        'AED ${_total.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          CombinedPickerResult(
                            variantId: _selectedVariant?.id,
                            variantName: _selectedVariant?.variantName,
                            basePrice: _basePrice,
                            extras: _extrasList,
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_shopping_cart, size: 20),
                      label: const Text(
                        'ADD TO CART',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariantTile(Variant v) {
    final isSelected = _selectedVariant?.id == v.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => setState(() => _selectedVariant = v),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primarySoft : AppColors.cardWhite,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderLight,
              width: isSelected ? 2 : 1.5,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  v.variantName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textDark,
                  ),
                ),
              ),
              Text(
                'AED ${v.price.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.success,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExtrasGroup(AddonGroup group) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            group.groupName,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          ...group.items.map((item) {
            final isSelected = _selectedExtras.contains(item.id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _selectedExtras.remove(item.id);
                    } else {
                      _selectedExtras.add(item.id);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color:
                    isSelected ? AppColors.primarySoft : AppColors.cardWhite,
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.borderLight,
                      width: isSelected ? 1.5 : 1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textMuted,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textDark,
                          ),
                        ),
                      ),
                      if (item.price > 0)
                        Text(
                          '+ AED ${item.price.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        )
                      else
                        const Text(
                          'Free',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: AppColors.textMuted,
        letterSpacing: 0.6,
      ),
    );
  }
}