import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/image_helper.dart';

/// Renders either a bundled asset image ("assets/images/...") or a base64 data URL.
class StoredImageView extends StatelessWidget {
  final String? source;
  final BoxFit fit;
  final Widget? placeholder;
  final double? width;
  final double? height;

  const StoredImageView({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final src = source?.trim();
    if (src == null || src.isEmpty) {
      return placeholder ?? _defaultPlaceholder(context);
    }

    if (src.startsWith('assets/')) {
      return Image.asset(
        src,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => placeholder ?? _defaultPlaceholder(context),
      );
    }

    final bytes = decodeBase64DataUrlSync(src);
    if (bytes != null) {
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => placeholder ?? _defaultPlaceholder(context),
      );
    }

    return placeholder ?? _defaultPlaceholder(context);
  }

  Widget _defaultPlaceholder(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: context.surfaceAltColor,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, size: 28, color: context.textMuted),
          const SizedBox(height: 4),
          Text(
            'No photo',
            style: AppTypography.sans(
              size: 11,
              weight: FontWeight.w500,
              color: context.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact square business monogram or uploaded logo.
class BusinessAvatar extends StatelessWidget {
  final String? logoDataUrl;
  final String businessName;
  final double size;

  const BusinessAvatar({
    super.key,
    required this.logoDataUrl,
    required this.businessName,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    if (logoDataUrl != null && logoDataUrl!.trim().isNotEmpty) {
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: StoredImageView(source: logoDataUrl, fit: BoxFit.contain),
        ),
      );
    }

    final letter =
        (businessName.trim().isEmpty ? 'L' : businessName.trim().substring(0, 1))
            .toUpperCase();

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        letter,
        style: AppTypography.display(
          size: size * 0.45,
          weight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
