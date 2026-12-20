import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/utils/image_url_utils.dart';
import 'common/app_shimmer.dart';

class AppCachedImage extends StatefulWidget {
  static const Map<String, String> defaultHttpHeaders = {
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
    'User-Agent': 'ScanAndGo/1.0 (Flutter; Android/iOS)',
  };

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
  State<AppCachedImage> createState() => _AppCachedImageState();
}

class _AppCachedImageState extends State<AppCachedImage> {
  static const int _maxAutoRetries = 2;

  int _attempt = 0;
  Timer? _retryTimer;

  @override
  void didUpdateWidget(covariant AppCachedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _retryTimer?.cancel();
      _attempt = 0;
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  void _scheduleAutoRetry(String resolvedUrl) {
    if (_attempt >= _maxAutoRetries) return;
    if (_retryTimer != null && _retryTimer!.isActive) return;

    final delayMs = _attempt == 0 ? 1200 : 2500;
    _retryTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      CachedNetworkImage.evictFromCache(resolvedUrl).catchError((_) => false);
      setState(() {
        _attempt += 1;
      });
    });
  }

  void _manualRetry(String resolvedUrl) {
    _retryTimer?.cancel();
    CachedNetworkImage.evictFromCache(resolvedUrl).catchError((_) => false);
    if (!mounted) return;
    setState(() {
      _attempt += 1;
    });
  }

  int? _resolveMemCacheWidth() {
    if (widget.memCacheWidth != null && widget.memCacheWidth! > 0) {
      return widget.memCacheWidth;
    }
    final w = widget.width;
    if (w != null && w.isFinite && w > 0) {
      return (w * 2).round().clamp(120, 900);
    }
    return 480;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBgColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final defaultIconColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    // Boşluk, protokol eksikliği ve HTTP (cleartext) adresleri burada düzeltilir.
    final resolvedUrl = normalizeImageUrl(widget.imageUrl);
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
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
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
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallback(context, defaultBgColor, defaultIconColor),
        ),
      );
    }

    final imageWidget = CachedNetworkImage(
      key: ValueKey('$resolvedUrl#$_attempt'),
      imageUrl: resolvedUrl,
      httpHeaders: AppCachedImage.defaultHttpHeaders,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      memCacheWidth: _resolveMemCacheWidth(),
      memCacheHeight: (widget.memCacheHeight != null && widget.memCacheHeight! > 0)
          ? widget.memCacheHeight
          : null,
      maxWidthDiskCache: 800,
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: const Duration(milliseconds: 100),
      placeholder: (context, url) =>
          widget.placeholder ?? _buildPlaceholder(context, defaultBgColor),
      errorWidget: (context, url, error) {
        _scheduleAutoRetry(resolvedUrl);
        return widget.errorWidget ??
            GestureDetector(
              onTap: () => _manualRetry(resolvedUrl),
              child: _buildFallback(context, defaultBgColor, defaultIconColor),
            );
      },
    );

    return _withBorderRadius(imageWidget);
  }

  Widget _withBorderRadius(Widget child) {
    if (widget.borderRadius == null) return child;
    return ClipRRect(borderRadius: widget.borderRadius!, child: child);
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
    return Container(
      width: widget.width,
      height: widget.height,
      color: bgColor,
      child: AppShimmer.box(
        context: context,
        width: widget.width,
        height: widget.height,
        borderRadius: widget.borderRadius,
      ),
    );
  }

  Widget _buildFallback(BuildContext context, Color bgColor, Color iconColor) {
    Widget fallback = Container(
      width: widget.width,
      height: widget.height,
      color: bgColor,
      child: Center(
        child: Icon(
          widget.fallbackIcon,
          color: iconColor,
          size: (widget.height != null && widget.height! < 50) ? 20 : 28,
        ),
      ),
    );

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: fallback,
      );
    }
    return fallback;
  }
}
