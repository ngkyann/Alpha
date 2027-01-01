import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme_manager.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';

/// Official download targets shown in the Web-only TopBar download dialog.
class _DownloadTarget {
  final AlphaGlyph icon;
  final String title;
  final String subtitleVi;
  final String subtitleEn;
  final String url;

  const _DownloadTarget({
    required this.icon,
    required this.title,
    required this.subtitleVi,
    required this.subtitleEn,
    required this.url,
  });
}

const String _releasesUrl = 'https://github.com/ngkyann/Alpha/releases/latest';
const String _websiteUrl = 'https://alpha-bet.pages.dev';

const List<_DownloadTarget> _officialTargets = [
  _DownloadTarget(
    icon: AlphaIcons.storage,
    title: 'Windows',
    subtitleVi: '.msi / .zip (x64)',
    subtitleEn: '.msi / .zip (x64)',
    url: _releasesUrl,
  ),
  _DownloadTarget(
    icon: AlphaIcons.api,
    title: 'Android',
    subtitleVi: '.apk • AI ngoại tuyến',
    subtitleEn: '.apk • offline AI',
    url: _releasesUrl,
  ),
  _DownloadTarget(
    icon: AlphaIcons.developerMode,
    title: 'Linux',
    subtitleVi: '.tar.gz (x64)',
    subtitleEn: '.tar.gz (x64)',
    url: _releasesUrl,
  ),
];

/// Web-only TopBar button placed to the left of the Temporary Chat hourglass.
/// Hidden completely on native apps (`!kIsWeb`).
class WebDownloadButton extends StatefulWidget {
  final bool isCompact;
  final bool? forceVisibleForTest;

  const WebDownloadButton({
    super.key,
    required this.isCompact,
    @visibleForTesting this.forceVisibleForTest,
  });

  @override
  State<WebDownloadButton> createState() => _WebDownloadButtonState();
}

class _WebDownloadButtonState extends State<WebDownloadButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final visible = widget.forceVisibleForTest ?? kIsWeb;
    if (!visible) return const SizedBox.shrink();

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final colors = Theme.of(context).colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final scale = _pressed ? 0.94 : (_hovered ? 1.04 : 1.0);

    if (widget.isCompact) {
      return Padding(
        padding: const EdgeInsets.only(right: 2),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: IconButton(
            key: const ValueKey('topbar-web-download-btn'),
            tooltip: isVi ? 'Tải ứng dụng' : 'Get App',
            visualDensity: VisualDensity.compact,
            onPressed: () => showWebDownloadDialog(context),
            icon: AnimatedSlide(
              offset: _hovered ? const Offset(0, 0.14) : Offset.zero,
              duration: duration,
              curve: Curves.easeOutCubic,
              child: AlphaIcon(
                AlphaIcons.download,
                size: 19,
                color: _hovered ? colors.primary : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final radius = visual.buttonRadius.clamp(6.0, 999.0);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: AnimatedScale(
          scale: scale,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: duration,
            decoration: BoxDecoration(
              color: _hovered
                  ? colors.primary.withValues(alpha: 0.14)
                  : colors.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: _hovered
                    ? colors.primary.withValues(alpha: 0.65)
                    : colors.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('topbar-web-download-btn'),
                onTap: () => showWebDownloadDialog(context),
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSlide(
                        offset: _hovered ? const Offset(0, 0.16) : Offset.zero,
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        child: AlphaIcon(
                          AlphaIcons.download,
                          size: 15,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isVi ? 'Tải ứng dụng' : 'Get App',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: _hovered ? colors.primary : colors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centered animated dialog presenting official Alpha native downloads.
Future<void> showWebDownloadDialog(BuildContext context) {
  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
  final dialogRadius = visual.dialogRadius.clamp(10.0, 28.0);

  Future<void> openUrl(String url) async {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https') return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isVi ? 'Đóng' : 'Close',
    barrierColor: Colors.black54,
    transitionDuration: AlphaMotion.effective(
      context,
      const Duration(milliseconds: 240),
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AlphaMotion.easeOut,
        reverseCurve: AlphaMotion.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogContext, _, _) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Material(
            color: colors.surface,
            elevation: 16,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(dialogRadius),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                visual.iconBtnRadius.clamp(6.0, 14.0),
                              ),
                            ),
                            child: Center(
                              child: AlphaIcon(
                                AlphaIcons.download,
                                size: 20,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isVi ? 'Tải Alpha' : 'Download Alpha',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: isVi ? 'Đóng' : 'Close',
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            icon: const AlphaIcon(AlphaIcons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isVi
                            ? 'AI cục bộ, mã hóa OS & API Gateway.'
                            : 'Offline AI, OS keychain & API Gateway.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final target in _officialTargets) ...[
                        _DownloadTargetTile(
                          target: target,
                          isVi: isVi,
                          onTap: () => openUrl(target.url),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        isVi
                            ? 'macOS / iOS: tự build từ mã nguồn.'
                            : 'macOS / iOS: build from source.',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => openUrl(_websiteUrl),
                            child: Text(isVi ? 'Trang chủ' : 'Website'),
                          ),
                          FilledButton.icon(
                            onPressed: () => openUrl(_releasesUrl),
                            icon: const AlphaIcon(AlphaIcons.openInNew, size: 16),
                            label: Text(
                              isVi ? 'GitHub Releases' : 'GitHub Releases',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DownloadTargetTile extends StatefulWidget {
  final _DownloadTarget target;
  final bool isVi;
  final VoidCallback onTap;

  const _DownloadTargetTile({
    required this.target,
    required this.isVi,
    required this.onTap,
  });

  @override
  State<_DownloadTargetTile> createState() => _DownloadTargetTileState();
}

class _DownloadTargetTileState extends State<_DownloadTargetTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final radius = visual.cardRadius.clamp(6.0, 16.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: _hovered
              ? colors.primary.withValues(alpha: 0.08)
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: _hovered
                ? colors.primary.withValues(alpha: 0.45)
                : colors.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: duration,
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(
                        alpha: _hovered ? 0.20 : 0.11,
                      ),
                      borderRadius: BorderRadius.circular(
                        visual.iconBtnRadius.clamp(4.0, 12.0),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: AlphaIcon(
                      widget.target.icon,
                      size: 18,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.target.title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: _hovered ? colors.primary : colors.onSurface,
                          ),
                        ),
                        Text(
                          widget.isVi
                              ? widget.target.subtitleVi
                              : widget.target.subtitleEn,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSlide(
                    offset: _hovered
                        ? const Offset(0.14, -0.14)
                        : Offset.zero,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: AlphaIcon(
                      AlphaIcons.openInNew,
                      size: 16,
                      color: _hovered
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
