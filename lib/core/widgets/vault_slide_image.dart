import 'dart:io';

import 'package:flutter/material.dart';

import '../storage/local_file_service.dart';
import '../theme/app_colors.dart';

/// Unified, traversal-safe slide image renderer across Android (`app_vault/`),
/// Web Camera (`blob:`), imported images (`data:image/`), and fallback cards.
class VaultSlideImage extends StatelessWidget {
  const VaultSlideImage({
    super.key,
    required this.relPath,
    required this.accent,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.emptyLabel,
  });

  final String relPath;
  final Color accent;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final String? emptyLabel;

  Widget _wrapRadius(Widget child) {
    if (borderRadius == null) return child;
    return ClipRRect(borderRadius: borderRadius!, child: child);
  }

  Widget _placeholder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      width: width,
      height: height,
      padding: emptyLabel != null ? const EdgeInsets.all(20) : null,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.22),
            surface,
          ],
        ),
        borderRadius: borderRadius ?? BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.slideshow_rounded,
              size: emptyLabel != null ? 52 : 22,
              color: accent,
            ),
            if (emptyLabel != null && emptyLabel!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                emptyLabel!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isDark ? Colors.white : AppColors.lightTextPrimary,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (relPath.startsWith('data:image/')) {
      try {
        final data = Uri.parse(relPath).data;
        if (data != null) {
          return _wrapRadius(
            Image.memory(
              data.contentAsBytes(),
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, __, ___) => _placeholder(context),
            ),
          );
        }
      } catch (_) {
        return _placeholder(context);
      }
    }

    if (relPath.startsWith('blob:') || relPath.startsWith('http')) {
      return _wrapRadius(
        Image.network(
          relPath,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => _placeholder(context),
        ),
      );
    }

    if (relPath.startsWith('demo://')) {
      return _placeholder(context);
    }

    return FutureBuilder<File>(
      future: LocalFileService.instance.resolveRelativeFile(relPath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null || !file.existsSync()) {
          return _placeholder(context);
        }
        return _wrapRadius(
          Image.file(
            file,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _placeholder(context),
          ),
        );
      },
    );
  }
}
