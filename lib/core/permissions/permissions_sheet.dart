import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../notifications/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'permission_service.dart';

/// Native runtime permission setup & diagnostic sheet for Camera, Microphone,
/// Local Storage / Photos, and Class Lecture Notifications.
class PermissionsSheet extends StatefulWidget {
  const PermissionsSheet({
    super.key,
    this.isFirstLaunchPrompt = false,
  });

  final bool isFirstLaunchPrompt;

  static Future<void> show(
    BuildContext context, {
    bool isFirstLaunchPrompt = false,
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
      builder: (_) => PermissionsSheet(
        isFirstLaunchPrompt: isFirstLaunchPrompt,
      ),
    );
  }

  @override
  State<PermissionsSheet> createState() => _PermissionsSheetState();
}

class _PermissionsSheetState extends State<PermissionsSheet>
    with WidgetsBindingObserver {
  AppPermissionSnapshot? _snapshot;
  bool _loading = true;
  bool _requestingAll = false;
  AppPermissionKind? _requestingKind;
  String? _bannerMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatuses();
    }
  }

  Future<void> _refreshStatuses() async {
    final snap = await PermissionService.instance.checkAll();
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _loading = false;
    });
  }

  Future<void> _grantAll() async {
    if (_requestingAll) return;
    setState(() {
      _requestingAll = true;
      _bannerMessage = null;
    });
    HapticFeedback.mediumImpact();

    try {
      final snap = await PermissionService.instance.requestAllEssential();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _bannerMessage = snap.allReady
            ? 'All essential permissions granted! Camera, Voice Notes, Local Storage & Class Alerts are ready.'
            : 'Updated permissions. Any item marked "Settings" can be enabled in system App Settings.';
      });
    } finally {
      if (mounted) {
        setState(() => _requestingAll = false);
      }
    }
  }

  Future<void> _requestOne(AppPermissionKind kind) async {
    if (_requestingKind != null || _requestingAll) return;
    final currentStatus = _snapshot?.statusFor(kind);
    if (currentStatus != null && currentStatus.isPermanentlyDenied) {
      await PermissionService.instance.openSystemSettings();
      return;
    }

    setState(() {
      _requestingKind = kind;
      _bannerMessage = null;
    });
    HapticFeedback.selectionClick();
    try {
      final result = await PermissionService.instance.requestSingle(kind);
      await _refreshStatuses();
      if (!mounted) return;
      if (result.isPermanentlyDenied) {
        setState(() {
          _bannerMessage =
              'Permission was previously denied. Tap "Settings" to enable it in App Settings.';
        });
      }
    } finally {
      if (mounted) setState(() => _requestingKind = null);
    }
  }

  Future<void> _testNotification() async {
    HapticFeedback.selectionClick();
    final granted =
        await PermissionService.instance.ensureNotificationPermission();
    await _refreshStatuses();
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _bannerMessage =
            'Enable notification permission first (or allow it in App Settings).';
      });
      return;
    }
    await NotificationService.instance.sendTestReminder();
    if (!mounted) return;
    setState(() {
      _bannerMessage =
          'Test notification dispatched! Lecture reminders will appear 5 min before scheduled classes.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final elev = isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final snap = _snapshot;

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
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.indigo.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.indigo.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.indigo,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isFirstLaunchPrompt
                            ? 'App Permissions Setup'
                            : 'Device Access & Permissions',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'Camera, Voice Notes, Local Storage & Class Alerts',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading || snap == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else ...[
              _PermissionTile(
                icon: Icons.photo_camera_rounded,
                accent: AppColors.indigo,
                title: 'Camera Access',
                subtitle: 'Snap lecture slides into private offline folders.',
                status: snap.camera,
                busy: _requestingKind == AppPermissionKind.camera,
                elev: elev,
                border: border,
                primary: primary,
                muted: muted,
                onTap: () => _requestOne(AppPermissionKind.camera),
              ),
              const SizedBox(height: 8),
              _PermissionTile(
                icon: Icons.mic_rounded,
                accent: AppColors.cyan,
                title: 'Microphone (Voice Access)',
                subtitle:
                    'Record and play back up to 5-min study voice explanations.',
                status: snap.microphone,
                busy: _requestingKind == AppPermissionKind.microphone,
                elev: elev,
                border: border,
                primary: primary,
                muted: muted,
                onTap: () => _requestOne(AppPermissionKind.microphone),
              ),
              const SizedBox(height: 8),
              _PermissionTile(
                icon: Icons.folder_copy_rounded,
                accent: AppColors.mint,
                title: 'Local Storage & Photos',
                subtitle:
                    'Import lecture images/PDFs and export or restore .zip backups.',
                status: snap.storage,
                busy: _requestingKind == AppPermissionKind.storage,
                elev: elev,
                border: border,
                primary: primary,
                muted: muted,
                onTap: () => _requestOne(AppPermissionKind.storage),
              ),
              const SizedBox(height: 8),
              _PermissionTile(
                icon: Icons.notifications_active_rounded,
                accent: AppColors.amber,
                title: 'Notifications',
                subtitle:
                    'Timetable reminders 5 minutes before each scheduled lecture.',
                status: snap.notifications,
                busy: _requestingKind == AppPermissionKind.notifications,
                elev: elev,
                border: border,
                primary: primary,
                muted: muted,
                onTap: () => _requestOne(AppPermissionKind.notifications),
              ),
              if (_bannerMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.indigo.withValues(alpha: 0.12),
                    borderRadius:
                        BorderRadius.circular(AppTheme.innerTileRadius),
                    border: Border.all(
                      color: AppColors.indigo.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Text(
                    _bannerMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: primary,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _requestingAll ? null : _grantAll,
                      style: FilledButton.styleFrom(
                        backgroundColor: snap.allReady
                            ? AppColors.mint
                            : AppColors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppTheme.pillRadius),
                        ),
                      ),
                      icon: _requestingAll
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              snap.allReady
                                  ? Icons.check_circle_rounded
                                  : Icons.security_rounded,
                              size: 18,
                            ),
                      label: Text(
                        snap.allReady
                            ? 'All Permissions Ready'
                            : 'Allow All Permissions',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _testNotification,
                      icon: const Icon(Icons.notifications_rounded, size: 17),
                      label: const Text('Test Alert'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          PermissionService.instance.openSystemSettings(),
                      icon: const Icon(Icons.settings_rounded, size: 17),
                      label: const Text('App Settings'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: () async {
                    await PermissionService.instance
                        .markInitialPromptCompleted();
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Text(
                    widget.isFirstLaunchPrompt ? 'Continue to Vault' : 'Done',
                    style: TextStyle(color: muted),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.busy,
    required this.elev,
    required this.border,
    required this.primary,
    required this.muted,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final PermissionStatus status;
  final bool busy;
  final Color elev;
  final Color border;
  final Color primary;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final granted =
        status.isGranted || status.isLimited || status.isProvisional;
    final permanentlyDenied = status.isPermanentlyDenied;
    final chipColor = granted
        ? AppColors.mint
        : (permanentlyDenied ? AppColors.coral : accent);
    final label = granted
        ? (status.isLimited ? 'Limited' : 'Allowed')
        : (permanentlyDenied ? 'Settings' : 'Allow');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: elev,
        borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
        border: Border.all(
          color: granted ? AppColors.mint.withValues(alpha: 0.45) : border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: primary, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(AppTheme.pillRadius),
            onTap: busy || granted ? null : onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: chipColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                border: Border.all(color: chipColor.withValues(alpha: 0.45)),
              ),
              child: busy
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: chipColor,
                      ),
                    )
                  : Text(
                      label,
                      style: TextStyle(
                        color: chipColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
