import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/portability/widgets/portability_sheet.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'app_update_service.dart';

/// Modal sheet displaying current app version, future-ready GitHub release
/// checks, APK download redirect, and optional auto-check toggle.
class AppUpdateSheet extends StatefulWidget {
  const AppUpdateSheet({
    super.key,
    this.initialResult,
  });

  final UpdateCheckResult? initialResult;

  static Future<void> show(
    BuildContext context, {
    UpdateCheckResult? initialResult,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.sheetRadius),
        ),
        side: BorderSide(color: border),
      ),
      builder: (_) => AppUpdateSheet(initialResult: initialResult),
    );
  }

  @override
  State<AppUpdateSheet> createState() => _AppUpdateSheetState();
}

class _AppUpdateSheetState extends State<AppUpdateSheet> {
  bool _checking = false;
  bool _autoCheck = true;
  UpdateCheckResult? _result;

  @override
  void initState() {
    super.initState();
    _result = widget.initialResult;
    _loadPrefsAndCheckIfNeeded();
  }

  Future<void> _loadPrefsAndCheckIfNeeded() async {
    final auto = await AppUpdateService.instance.isAutoCheckEnabled();
    if (!mounted) return;
    setState(() => _autoCheck = auto);
    if (_result == null) {
      await _runCheck();
    }
  }

  Future<void> _runCheck() async {
    if (_checking) return;
    setState(() => _checking = true);
    final res = await AppUpdateService.instance.checkForUpdates();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = res;
    });
  }

  Future<void> _openTarget(Uri uri) async {
    HapticFeedback.selectionClick();
    final launched = await AppUpdateService.openVerifiedReleaseUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Visit ${uri.toString()} to download the APK.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final elev = isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final result = _result;
    final release = result?.release;
    final hasUpdate = result?.hasUpdate ?? false;
    final accent = switch (result?.status) {
      UpdateCheckStatus.updateRequired => AppColors.coral,
      UpdateCheckStatus.updateAvailable => AppColors.amber,
      UpdateCheckStatus.upToDate ||
      UpdateCheckStatus.noPublishedRelease =>
        AppColors.mint,
      _ => AppColors.cyan,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(
                    hasUpdate
                        ? Icons.system_update_rounded
                        : Icons.verified_rounded,
                    color: accent,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasUpdate ? 'App Update Available' : 'App Updates',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'Installed v${AppUpdateService.currentVersion} (build ${AppUpdateService.currentBuild})',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Status Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: elev,
                borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: _checking
                  ? const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text('Checking GitHub Releases safely...'),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result?.message ??
                              'Tap Check Now to inspect GitHub Releases.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (result?.release != null &&
                            result!.release!.notes.isNotEmpty &&
                            hasUpdate) ...[
                          const SizedBox(height: 8),
                          Text(
                            result.release!.notes,
                            maxLines: 10,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: muted),
                          ),
                        ],
                      ],
                    ),
            ),
            if (hasUpdate &&
                (kIsWeb || defaultTargetPlatform == TargetPlatform.android)) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.indigo.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                  border: Border.all(
                    color: AppColors.indigo.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.shield_rounded,
                          size: 16,
                          color: AppColors.indigo,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Keep Your Data Safe While Updating',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Signed v1.2.2+ releases update in-place cleanly without losing slides or notes. If upgrading from an older v1.0.0–v1.2.1 build gives a package conflict: export Backup (.zip) first, uninstall the old APK, install the new APK, then tap Restore (.zip).',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        final navContext = Navigator.of(context).context;
                        Navigator.of(context).pop();
                        if (navContext.mounted) {
                          PortabilitySheet.show(navContext);
                        }
                      },
                      icon: const Icon(Icons.archive_rounded, size: 16),
                      label: const Text('Backup Vault (.zip) First'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Auto-check toggle
            Material(
              color: elev,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
                side: BorderSide(color: border),
              ),
              child: SwitchListTile.adaptive(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                title: Text(
                  'Notify on new GitHub Releases',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                subtitle: Text(
                  'Only reads public GitHub release metadata — zero personal data leaves your device.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: _autoCheck,
                onChanged: (val) async {
                  setState(() => _autoCheck = val);
                  await AppUpdateService.instance.setAutoCheckEnabled(val);
                },
              ),
            ),
            const SizedBox(height: 16),

            // Actions
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (release != null && hasUpdate)
                  FilledButton.icon(
                    onPressed: () => _openTarget(release.preferredActionUri),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      release.preferredActionUri != release.releasePageUri
                          ? 'Download (${release.tagName})'
                          : 'Open GitHub Release',
                    ),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: () =>
                        _openTarget(AppUpdateService.releasesPageUri),
                    icon: const Icon(Icons.open_in_new_rounded, size: 17),
                    label: const Text('GitHub Releases'),
                  ),
                TextButton.icon(
                  onPressed: _checking ? null : _runCheck,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Check Now'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
