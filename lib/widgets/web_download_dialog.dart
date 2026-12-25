import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'alpha_icons.dart';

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
    title: 'Windows (.msi / .zip)',
    subtitleVi: 'Bộ cài WiX .msi hoặc bản portable .zip (x64)',
    subtitleEn: 'WiX .msi installer or portable .zip (x64)',
    url: _releasesUrl,
  ),
  _DownloadTarget(
    icon: AlphaIcons.api,
    title: 'Android (.apk)',
    subtitleVi: 'Gói APK tách kiến trúc, chạy ngoại tuyến với Alpha AI',
    subtitleEn: 'Split-ABI APK with offline Alpha AI support',
    url: _releasesUrl,
  ),
  _DownloadTarget(
    icon: AlphaIcons.developerMode,
    title: 'Linux (.tar.gz)',
    subtitleVi: 'Bản đóng gói x64 chạy trực tiếp trên Linux desktop',
    subtitleEn: 'Standalone x64 bundle for Linux desktop',
    url: _releasesUrl,
  ),
];

/// Web-only TopBar button placed to the left of the Temporary Chat hourglass.
/// Hidden completely on native apps (`!kIsWeb`).
class WebDownloadButton extends StatelessWidget {
  final bool isCompact;
  final bool? forceVisibleForTest;

  const WebDownloadButton({
    super.key,
    required this.isCompact,
    @visibleForTesting this.forceVisibleForTest,
  });

  @override
  Widget build(BuildContext context) {
    final visible = forceVisibleForTest ?? kIsWeb;
    if (!visible) return const SizedBox.shrink();

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final colors = Theme.of(context).colorScheme;

    if (isCompact) {
      return Padding(
        padding: const EdgeInsets.only(right: 2),
        child: IconButton(
          key: const ValueKey('topbar-web-download-btn'),
          tooltip: isVi ? 'Tải ứng dụng' : 'Get App',
          visualDensity: VisualDensity.compact,
          onPressed: () => showWebDownloadDialog(context),
          icon: AlphaIcon(
            AlphaIcons.download,
            size: 19,
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
        shape: StadiumBorder(
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('topbar-web-download-btn'),
          onTap: () => showWebDownloadDialog(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AlphaIcon(
                  AlphaIcons.download,
                  size: 15,
                  color: colors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  isVi ? 'Tải ứng dụng' : 'Get App',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog presenting official Alpha native downloads and security advantages.
Future<void> showWebDownloadDialog(BuildContext context) {
  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  final theme = Theme.of(context);
  final colors = theme.colorScheme;

  Future<void> openUrl(String url) async {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https') return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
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
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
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
                        isVi ? 'Tải ứng dụng Alpha' : 'Download Alpha',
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
                const SizedBox(height: 10),
                Text(
                  isVi
                      ? 'Bản native hỗ trợ đầy đủ Alpha AI cục bộ (.gguf), lưu API key bằng kho mã hóa hệ điều hành và Local API Gateway.'
                      : 'Native builds unlock offline Alpha AI (.gguf), OS keychain encryption, and the full Local API Gateway.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                for (final target in _officialTargets) ...[
                  Material(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => openUrl(target.url),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            AlphaIcon(
                              target.icon,
                              size: 20,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    target.title,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    isVi
                                        ? target.subtitleVi
                                        : target.subtitleEn,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AlphaIcon(
                              AlphaIcons.openInNew,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                Text(
                  isVi
                      ? 'macOS và iOS chưa phát hành bản build sẵn — bạn có thể tự build từ mã nguồn. Chỉ tải từ GitHub Releases chính thức hoặc alpha-bet.pages.dev.'
                      : 'macOS and iOS installers are not pre-built yet — build from source. Only download from official GitHub Releases or alpha-bet.pages.dev.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.4,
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
                        isVi ? 'Mở GitHub Releases' : 'GitHub Releases',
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
  );
}
