
import 'package:flutter/material.dart';

import '../../../config/app_config.dart';
import '../../../config/theme.dart';
import '../../../models/menu.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedName = product.name.trim();

    final initials = trimmedName.isNotEmpty
        ? trimmedName.substring(0, 1).toUpperCase()
        : '?';

    final borderRadius = BorderRadius.circular(14);

    return Material(
      color: AppColors.cardWhite,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.07),
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        splashColor: AppColors.primary.withValues(alpha: 0.08),
        highlightColor: AppColors.primary.withValues(alpha: 0.035),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: borderRadius,
            border: Border.all(
              color: AppColors.borderLight,
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Product image
                  Expanded(
                    flex: 5,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      child: product.image != null &&
                          product.image!.isNotEmpty
                          ? Image.network(
                        _buildImageUrl(product.image!),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) {
                          return _buildInitials(initials);
                        },
                      )
                          : _buildInitials(initials),
                    ),
                  ),

                  // Product information
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: AppColors.textDark,
                            ),
                          ),

                          // Price
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'AED ${product.price.toStringAsFixed(2)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Variant and extras indicators
              Positioned(
                top: 7,
                right: 7,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (product.hasVariants)
                      _buildBadge(
                        label: 'V',
                        color: AppColors.primary,
                        tooltip: 'Variants available',
                      ),

                    if (product.hasExtras)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: _buildBadge(
                          label: '+',
                          color: AppColors.warning,
                          tooltip: 'Extras available',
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

  Widget _buildBadge({
    required String label,
    required Color color,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: 23,
          minHeight: 23,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(7),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildInitials(String initials) {
    return Container(
      color: AppColors.primarySoft,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }

  String _buildImageUrl(String image) {
    final base = AppConfig.serverUrl ?? '';

    if (image.startsWith('http')) return image;
    if (image.startsWith('/')) return '$base$image';

    return '$base/$image';
  }
}
