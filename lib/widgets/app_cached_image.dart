import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/utils/image_url_utils.dart';
import 'common/app_shimmer.dart';

class AppCachedImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final IconData fallbackIcon;
  final int? memCacheWidth;
  final int? memCacheHeight;

  const AppCachedImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.fallbackIcon = Icons.fastfood_outlined,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBgColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final defaultIconColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    // Boşluk, protokol eksikliği ve HTTP (cleartext) adresleri burada düzeltilir.
    final resolvedUrl = normalizeImageUrl(imageUrl);
    if (resolvedUrl.isEmpty) {
      return _buildFallback(context, defaultBgColor, defaultIconColor);
    }

    // Base64 gömülü görseller (data:image/...;base64,...)
    if (resolvedUrl.startsWith('data:image')) {
      final bytes = _decodeDataUri(resolvedUrl);
      if (bytes == null) {
        return _buildFallback(context, defaultBgColor, defaultIconColor);
      }
      return _withBorderRadius(
        Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallback(context, defaultBgColor, defaultIconColor),
        ),
      );
    }

    // Uygulama içi varlıklar (assets/...)
    if (resolvedUrl.startsWith('assets/') || resolvedUrl.startsWith('asset:')) {
      final assetPath = resolvedUrl.startsWith('asset:')
          ? resolvedUrl.substring('asset:'.length)
          : resolvedUrl;
      return _withBorderRadius(
        Image.asset(
          assetPath,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallback(context, defaultBgColor, defaultIconColor),
        ),
      );
    }

    final imageWidget = CachedNetworkImage(
      imageUrl: resolvedUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: memCacheWidth ?? (width != null && width != double.infinity ? (width! * 2).toInt() : 400),
      memCacheHeight: memCacheHeight ?? (height != null && height != double.infinity ? (height! * 2).toInt() : 400),
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: const Duration(milliseconds: 100),
      placeholder: (context, url) => placeholder ?? _buildPlaceholder(context, defaultBgColor),
      errorWidget: (context, url, error) => errorWidget ?? _buildFallback(context, defaultBgColor, defaultIconColor),
    );

    return _withBorderRadius(imageWidget);
  }

  Widget _withBorderRadius(Widget child) {
    if (borderRadius == null) return child;
    return ClipRRect(borderRadius: borderRadius!, child: child);
  }

  Uint8List? _decodeDataUri(String dataUri) {
    try {
      final commaIndex = dataUri.indexOf(',');
      if (commaIndex < 0 || commaIndex == dataUri.length - 1) return null;
      final meta = dataUri.substring(0, commaIndex).toLowerCase();
      final payload = dataUri.substring(commaIndex + 1);
      if (meta.contains(';base64')) {
        return base64Decode(payload);
      }
      return Uint8List.fromList(Uri.decodeComponent(payload).codeUnits);
    } catch (_) {
      return null;
    }
  }

  Widget _buildPlaceholder(BuildContext context, Color bgColor) {
    return AppShimmer.box(
      context: context,
      width: width,
      height: height,
      borderRadius: borderRadius,
    );
  }

  Widget _buildFallback(BuildContext context, Color bgColor, Color iconColor) {
    Widget fallback = Container(
      width: width,
      height: height,
      color: bgColor,
      child: Center(
        child: Icon(
          fallbackIcon,
          color: iconColor,
          size: (height != null && height! < 50) ? 20 : 28,
        ),
      ),
    );

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: fallback,
      );
    }
    return fallback;
  }
}
