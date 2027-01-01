import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_season.dart';
import '../core/theme_manager.dart';
import 'alpha_icon_pack_variants.dart';
import 'alpha_icon_painters_brand.dart';
import 'alpha_icon_painters_domain.dart';
import 'alpha_icon_painters_ui.dart';
import 'material_icon_fallback.dart';

/// Semantic glyph catalog for Alpha's 100% pure-Dart vector icon system.
///
/// Zero icon-font dependency (eliminates missing-glyph/tofu bugs across Web,
/// Windows, Linux, Android, and iOS). Designed on a unified 24×24 grid with
/// subtle sculpted duotone tint inspired by `icon-illustration-systems` and
/// `dimensional-icons` — original silhouettes rather than 1:1 clones.
enum AlphaGlyph {
  // Brand & signature
  autoAi,
  localAi,
  send,
  stop,
  branch,
  abCompare,
  compress,
  aiControls,
  sidebarToggle,
  newChat,
  freeKey,
  paidKey,
  chatBubble,

  // Navigation & chrome
  back,
  arrowDown,
  arrowUp,
  chevronLeft,
  chevronRight,
  chevronDown,
  chevronUp,
  expandMore,
  menu,
  menuOpen,
  close,
  more,
  openInNew,
  expand,
  settings,

  // Actions
  add,
  addCircle,
  edit,
  copy,
  delete,
  deleteSweep,
  search,
  searchOff,
  refresh,
  replay,
  restore,
  sync,
  play,
  swap,
  selectAll,
  pin,
  pinOff,
  archive,
  unarchive,
  download,
  downloadDone,
  fileDownload,
  fileUpload,
  uploadFile,
  attach,
  camera,
  gallery,
  infinity,
  hourglass,
  moreTime,
  history,

  // AI, Engineering, Security, Status & Media
  sparkles,
  wand,
  bot,
  memory,
  fork,
  balance,
  bolt,
  reasoning,
  lightbulb,
  summarize,
  shortText,
  explore,
  webSearch,
  language,
  voice,
  target,
  hub,
  plugin,
  layers,
  category,
  code,
  developerMode,
  api,
  server,
  analytics,
  stats,
  storage,
  database,
  rule,
  tag,
  label,
  keyboard,
  link,
  linkOff,
  palette,
  themeSystem,
  key,
  keyOff,
  paid,
  free,
  moneyOff,
  lock,
  shield,
  shieldCheck,
  verified,
  policy,
  terms,
  privacy,
  book,
  eye,
  eyeOff,
  check,
  checkCircle,
  circle,
  error,
  warning,
  info,
  help,
  cloudDone,
  user,
  account,
  premium,
  file,
  fileText,
  filePdf,
  fileSheet,
  fileSlides,
  image,
  brokenImage,
}

/// Semantic alias registry mapping Alpha's UI names to `AlphaGlyph`.
abstract final class AlphaIcons {
  // Navigation & chrome
  static const AlphaGlyph back = AlphaGlyph.back;
  static const AlphaGlyph arrowDown = AlphaGlyph.arrowDown;
  static const AlphaGlyph arrowUp = AlphaGlyph.arrowUp;
  static const AlphaGlyph chevronLeft = AlphaGlyph.chevronLeft;
  static const AlphaGlyph chevronRight = AlphaGlyph.chevronRight;
  static const AlphaGlyph chevronDown = AlphaGlyph.chevronDown;
  static const AlphaGlyph chevronUp = AlphaGlyph.chevronUp;
  static const AlphaGlyph expandMore = AlphaGlyph.expandMore;
  static const AlphaGlyph menu = AlphaGlyph.menu;
  static const AlphaGlyph menuOpen = AlphaGlyph.menuOpen;
  static const AlphaGlyph sidebar = AlphaGlyph.sidebarToggle;
  static const AlphaGlyph close = AlphaGlyph.close;
  static const AlphaGlyph more = AlphaGlyph.more;
  static const AlphaGlyph openInNew = AlphaGlyph.openInNew;
  static const AlphaGlyph expand = AlphaGlyph.expand;
  static const AlphaGlyph settings = AlphaGlyph.settings;

  // Actions
  static const AlphaGlyph add = AlphaGlyph.add;
  static const AlphaGlyph addCircle = AlphaGlyph.addCircle;
  static const AlphaGlyph newChat = AlphaGlyph.newChat;
  static const AlphaGlyph edit = AlphaGlyph.edit;
  static const AlphaGlyph copy = AlphaGlyph.copy;
  static const AlphaGlyph delete = AlphaGlyph.delete;
  static const AlphaGlyph deleteSweep = AlphaGlyph.deleteSweep;
  static const AlphaGlyph search = AlphaGlyph.search;
  static const AlphaGlyph searchOff = AlphaGlyph.searchOff;
  static const AlphaGlyph refresh = AlphaGlyph.refresh;
  static const AlphaGlyph replay = AlphaGlyph.replay;
  static const AlphaGlyph restore = AlphaGlyph.restore;
  static const AlphaGlyph sync = AlphaGlyph.sync;
  static const AlphaGlyph play = AlphaGlyph.play;
  static const AlphaGlyph stop = AlphaGlyph.stop;
  static const AlphaGlyph swap = AlphaGlyph.swap;
  static const AlphaGlyph selectAll = AlphaGlyph.selectAll;
  static const AlphaGlyph pin = AlphaGlyph.pin;
  static const AlphaGlyph pinOff = AlphaGlyph.pinOff;
  static const AlphaGlyph archive = AlphaGlyph.archive;
  static const AlphaGlyph unarchive = AlphaGlyph.unarchive;
  static const AlphaGlyph download = AlphaGlyph.download;
  static const AlphaGlyph downloadDone = AlphaGlyph.downloadDone;
  static const AlphaGlyph fileDownload = AlphaGlyph.fileDownload;
  static const AlphaGlyph fileUpload = AlphaGlyph.fileUpload;
  static const AlphaGlyph uploadFile = AlphaGlyph.uploadFile;
  static const AlphaGlyph attach = AlphaGlyph.attach;
  static const AlphaGlyph camera = AlphaGlyph.camera;
  static const AlphaGlyph gallery = AlphaGlyph.gallery;

  // Chat, AI, Orchestration & Versioning
  static const AlphaGlyph sparkles = AlphaGlyph.sparkles;
  static const AlphaGlyph wand = AlphaGlyph.wand;
  static const AlphaGlyph chatBubble = AlphaGlyph.chatBubble;
  static const AlphaGlyph bot = AlphaGlyph.bot;
  static const AlphaGlyph memory = AlphaGlyph.memory;
  static const AlphaGlyph controls = AlphaGlyph.aiControls;
  static const AlphaGlyph branch = AlphaGlyph.branch;
  static const AlphaGlyph fork = AlphaGlyph.fork;
  static const AlphaGlyph compare = AlphaGlyph.abCompare;
  static const AlphaGlyph compress = AlphaGlyph.compress;
  static const AlphaGlyph infinity = AlphaGlyph.infinity;
  static const AlphaGlyph hourglass = AlphaGlyph.hourglass;
  static const AlphaGlyph moreTime = AlphaGlyph.moreTime;
  static const AlphaGlyph history = AlphaGlyph.history;
  static const AlphaGlyph balance = AlphaGlyph.balance;
  static const AlphaGlyph bolt = AlphaGlyph.bolt;
  static const AlphaGlyph reasoning = AlphaGlyph.reasoning;
  static const AlphaGlyph lightbulb = AlphaGlyph.lightbulb;
  static const AlphaGlyph summarize = AlphaGlyph.summarize;
  static const AlphaGlyph shortText = AlphaGlyph.shortText;
  static const AlphaGlyph explore = AlphaGlyph.explore;
  static const AlphaGlyph webSearch = AlphaGlyph.webSearch;
  static const AlphaGlyph language = AlphaGlyph.language;
  static const AlphaGlyph voice = AlphaGlyph.voice;
  static const AlphaGlyph target = AlphaGlyph.target;
  static const AlphaGlyph hub = AlphaGlyph.hub;
  static const AlphaGlyph plugin = AlphaGlyph.plugin;
  static const AlphaGlyph layers = AlphaGlyph.layers;
  static const AlphaGlyph category = AlphaGlyph.category;
  static const AlphaGlyph code = AlphaGlyph.code;
  static const AlphaGlyph developerMode = AlphaGlyph.developerMode;
  static const AlphaGlyph api = AlphaGlyph.api;
  static const AlphaGlyph server = AlphaGlyph.server;
  static const AlphaGlyph analytics = AlphaGlyph.analytics;
  static const AlphaGlyph stats = AlphaGlyph.stats;
  static const AlphaGlyph storage = AlphaGlyph.storage;
  static const AlphaGlyph database = AlphaGlyph.database;
  static const AlphaGlyph rule = AlphaGlyph.rule;
  static const AlphaGlyph tag = AlphaGlyph.tag;
  static const AlphaGlyph label = AlphaGlyph.label;
  static const AlphaGlyph keyboard = AlphaGlyph.keyboard;
  static const AlphaGlyph link = AlphaGlyph.link;
  static const AlphaGlyph linkOff = AlphaGlyph.linkOff;
  static const AlphaGlyph palette = AlphaGlyph.palette;
  static const AlphaGlyph themeSystem = AlphaGlyph.themeSystem;

  // Keys, Tier & Security
  static const AlphaGlyph key = AlphaGlyph.freeKey;
  static const AlphaGlyph keyOff = AlphaGlyph.keyOff;
  static const AlphaGlyph paid = AlphaGlyph.paidKey;
  static const AlphaGlyph free = AlphaGlyph.free;
  static const AlphaGlyph moneyOff = AlphaGlyph.moneyOff;
  static const AlphaGlyph lock = AlphaGlyph.lock;
  static const AlphaGlyph shield = AlphaGlyph.shield;
  static const AlphaGlyph shieldCheck = AlphaGlyph.shieldCheck;
  static const AlphaGlyph verified = AlphaGlyph.verified;
  static const AlphaGlyph policy = AlphaGlyph.policy;
  static const AlphaGlyph terms = AlphaGlyph.terms;
  static const AlphaGlyph privacy = AlphaGlyph.privacy;
  static const AlphaGlyph book = AlphaGlyph.book;
  static const AlphaGlyph eye = AlphaGlyph.eye;
  static const AlphaGlyph eyeOff = AlphaGlyph.eyeOff;

  // Status & User
  static const AlphaGlyph check = AlphaGlyph.check;
  static const AlphaGlyph checkCircle = AlphaGlyph.checkCircle;
  static const AlphaGlyph circle = AlphaGlyph.circle;
  static const AlphaGlyph error = AlphaGlyph.error;
  static const AlphaGlyph warning = AlphaGlyph.warning;
  static const AlphaGlyph info = AlphaGlyph.info;
  static const AlphaGlyph help = AlphaGlyph.help;
  static const AlphaGlyph cloudDone = AlphaGlyph.cloudDone;
  static const AlphaGlyph user = AlphaGlyph.user;
  static const AlphaGlyph account = AlphaGlyph.account;
  static const AlphaGlyph premium = AlphaGlyph.premium;

  // Files & Media
  static const AlphaGlyph file = AlphaGlyph.file;
  static const AlphaGlyph fileText = AlphaGlyph.fileText;
  static const AlphaGlyph filePdf = AlphaGlyph.filePdf;
  static const AlphaGlyph fileSheet = AlphaGlyph.fileSheet;
  static const AlphaGlyph fileSlides = AlphaGlyph.fileSlides;
  static const AlphaGlyph image = AlphaGlyph.image;
  static const AlphaGlyph brokenImage = AlphaGlyph.brokenImage;
}

/// Renders an `AlphaGlyph` using Alpha's pure-Dart sculpted vector painter.
/// Inherits `size` and `color` from `IconTheme.of(context)` automatically.
class AlphaIcon extends StatelessWidget {
  final AlphaGlyph glyph;
  final double? size;
  final Color? color;
  final bool filled;
  final double? strokeWeight;
  final String? semanticLabel;

  const AlphaIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final effectiveSize = size ?? iconTheme.size ?? 24.0;
    final themeOpacity = iconTheme.opacity ?? 1.0;
    final baseColor =
        color ?? iconTheme.color ?? Theme.of(context).colorScheme.onSurface;
    final effectiveColor = themeOpacity < 1.0
        ? baseColor.withValues(alpha: baseColor.a * themeOpacity)
        : baseColor;

    return ValueListenableBuilder<AppIconPack>(
      valueListenable: ThemeManager().iconPack,
      builder: (context, pack, _) {
        final Widget glyphWidget;
        if (pack == AppIconPack.defaultFlutter) {
          glyphWidget = Icon(
            materialIconForGlyph(glyph),
            size: effectiveSize,
            color: effectiveColor,
          );
        } else {
          final isMinimal = pack == AppIconPack.minimal;
          final isSeasonal = pack == AppIconPack.seasonal;
          final activeSeason = isSeasonal
              ? ThemeManager().activeSeason()
              : null;
          final resolvedColor = isSeasonal && color == null
              ? Color.lerp(
                  effectiveColor,
                  activeSeason!.accentColor,
                  0.62,
                )!
              : effectiveColor;
          final effectiveStroke =
              strokeWeight ??
              (isMinimal
                  ? (effectiveSize <= 16.0 ? 1.15 : 1.0)
                  : (isSeasonal
                        ? (effectiveSize <= 16.0
                              ? 1.96
                              : (effectiveSize >= 28.0 ? 1.66 : 1.84))
                        : (effectiveSize <= 16.0
                              ? 1.88
                              : (effectiveSize >= 28.0 ? 1.55 : 1.72))));

          glyphWidget = SizedBox(
            width: effectiveSize,
            height: effectiveSize,
            child: CustomPaint(
              painter: AlphaVectorPainter(
                glyph: glyph,
                pack: pack,
                season: activeSeason,
                color: resolvedColor,
                filled: isMinimal ? false : filled,
                strokeWeight: effectiveStroke,
                washAlpha: isMinimal ? 0.0 : (isSeasonal ? 0.22 : 0.14),
                haloAlpha: isSeasonal ? 0.22 : 0.0,
                iconScale: isMinimal ? 0.88 : (isSeasonal ? 0.94 : 1.0),
                strokeCap: isMinimal ? StrokeCap.square : StrokeCap.round,
                strokeJoin: isMinimal ? StrokeJoin.miter : StrokeJoin.round,
              ),
            ),
          );
        }

        // Guard against oversized Icon/prefixIcon minWidth/minHeight constraints.
        final centered = Center(
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: glyphWidget,
        );
        if (semanticLabel == null) return centered;
        return Semantics(label: semanticLabel, child: centered);
      },
    );
  }
}

/// Pure-Dart vector painter whose geometry, stroke endings, layering, and
/// micro-ornaments change distinctly per [AppIconPack].
class AlphaVectorPainter extends CustomPainter {
  final AlphaGlyph glyph;
  final AppIconPack pack;
  final AppSeason? season;
  final Color color;
  final bool filled;
  final double strokeWeight;
  final double washAlpha;
  final double haloAlpha;
  final double iconScale;
  final StrokeCap strokeCap;
  final StrokeJoin strokeJoin;

  const AlphaVectorPainter({
    required this.glyph,
    required this.color,
    required this.filled,
    required this.strokeWeight,
    this.pack = AppIconPack.alpha,
    this.season,
    this.washAlpha = 0.14,
    this.haloAlpha = 0.0,
    this.iconScale = 1.0,
    this.strokeCap = StrokeCap.round,
    this.strokeJoin = StrokeJoin.round,
  });

  bool get hasSeasonOrnament => pack == AppIconPack.seasonal && season != null;

  void _dispatchGlyph(String name, AlphaPainterCtx ctx, AppIconPack activePack) {
    if (activePack == AppIconPack.minimal && paintMinimalGlyph(name, ctx)) {
      return;
    }
    if (activePack == AppIconPack.seasonal &&
        season != null &&
        paintSeasonalGlyph(name, ctx, season!)) {
      return;
    }
    if (paintBrandGlyph(name, ctx)) return;
    if (paintUiGlyph(name, ctx)) return;
    paintDomainGlyph(name, ctx);
  }

  void _paintSeasonOrnament(Canvas canvas, AppSeason activeSeason) {
    final accent = Color.lerp(color, activeSeason.accentColor, 0.72) ?? color;
    final p = Paint()
      ..color = accent.withValues(alpha: accent.a * 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dot = Paint()
      ..color = accent.withValues(alpha: accent.a * 0.92)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(19.9, 4.1);
    switch (activeSeason) {
      case AppSeason.winter:
        // Crisp 4-point ice crystal star glint.
        canvas.drawLine(const Offset(0, -2.5), const Offset(0, 2.5), p);
        canvas.drawLine(const Offset(-2.5, 0), const Offset(2.5, 0), p);
        canvas.drawLine(const Offset(-1.3, -1.3), const Offset(1.3, 1.3), p);
        canvas.drawLine(const Offset(1.3, -1.3), const Offset(-1.3, 1.3), p);
      case AppSeason.spring:
        // Delicate tilted sakura petal.
        canvas.rotate(-0.62);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 4.2, height: 2.3),
          dot,
        );
      case AppSeason.summer:
        // Micro sun dot with three angled rays.
        canvas.drawCircle(Offset.zero, 1.25, dot);
        canvas.drawLine(const Offset(0, -2.9), const Offset(0, -2.0), p);
        canvas.drawLine(const Offset(2.9, 0), const Offset(2.0, 0), p);
        canvas.drawLine(const Offset(2.1, -2.1), const Offset(1.4, -1.4), p);
      case AppSeason.autumn:
        // Sharp diamond maple leaf.
        final leaf = Path()
          ..moveTo(0, -2.6)
          ..lineTo(2.1, 0)
          ..lineTo(0, 2.6)
          ..lineTo(-2.1, 0)
          ..close();
        canvas.rotate(0.28);
        canvas.drawPath(leaf, dot);
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final baseScale = math.min(size.width, size.height) / 24.0;
    canvas.save();
    canvas.translate(
      (size.width - 24.0 * baseScale) * 0.5,
      (size.height - 24.0 * baseScale) * 0.5,
    );
    canvas.scale(baseScale, baseScale);

    final name = glyph.name;
    final isMinimal = pack == AppIconPack.minimal;
    final isSeasonal = pack == AppIconPack.seasonal;

    // Minimal blueprint mode: sharp square caps, miter joins, crisp hairline frame inset.
    if (isMinimal) {
      canvas.save();
      canvas.translate(12.0 * (1.0 - iconScale), 12.0 * (1.0 - iconScale));
      canvas.scale(iconScale, iconScale);
      final ctx = AlphaPainterCtx(
        canvas: canvas,
        stroke: Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWeight
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter
          ..strokeMiterLimit = 2.0,
        thin: Paint()
          ..color = color.withValues(alpha: color.a * 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWeight * 0.76
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter
          ..strokeMiterLimit = 2.0,
        fill: Paint()
          ..color = color
          ..style = PaintingStyle.fill,
        wash: Paint()
          ..color = Colors.transparent
          ..style = PaintingStyle.fill,
        filled: filled,
      );
      _dispatchGlyph(name, ctx, AppIconPack.minimal);
      canvas.restore();
      canvas.restore();
      return;
    }

    // Seasonal artisanal mode: soft glowing halo pass + slightly inset icon + corner motif.
    if (isSeasonal) {
      canvas.save();
      canvas.translate(0.5, 0.9);
      canvas.scale(iconScale, iconScale);
      if (haloAlpha > 0) {
        final haloCtx = AlphaPainterCtx(
          canvas: canvas,
          stroke: Paint()
            ..color = color.withValues(alpha: color.a * haloAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWeight * 2.15
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
          thin: Paint()
            ..color = color.withValues(alpha: color.a * haloAlpha * 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWeight * 1.7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
          fill: Paint()
            ..color = color.withValues(alpha: color.a * haloAlpha)
            ..style = PaintingStyle.fill,
          wash: Paint()
            ..color = color.withValues(alpha: color.a * washAlpha)
            ..style = PaintingStyle.fill,
          filled: filled,
        );
        _dispatchGlyph(name, haloCtx, AppIconPack.seasonal);
      }

      final mainCtx = AlphaPainterCtx(
        canvas: canvas,
        stroke: Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWeight
          ..strokeCap = strokeCap
          ..strokeJoin = strokeJoin,
        thin: Paint()
          ..color = color.withValues(alpha: color.a * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWeight * 0.82
          ..strokeCap = strokeCap
          ..strokeJoin = strokeJoin,
        fill: Paint()
          ..color = color
          ..style = PaintingStyle.fill,
        wash: Paint()
          ..color = color.withValues(alpha: color.a * washAlpha * 0.5)
          ..style = PaintingStyle.fill,
        filled: filled,
      );
      _dispatchGlyph(name, mainCtx, AppIconPack.seasonal);
      canvas.restore();

      if (season != null) {
        _paintSeasonOrnament(canvas, season!);
      }
      canvas.restore();
      return;
    }

    // Default Alpha sculpted duotone style.
    final ctx = AlphaPainterCtx(
      canvas: canvas,
      stroke: Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWeight
        ..strokeCap = strokeCap
        ..strokeJoin = strokeJoin,
      thin: Paint()
        ..color = color.withValues(alpha: color.a * 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWeight * 0.82
        ..strokeCap = strokeCap
        ..strokeJoin = strokeJoin,
      fill: Paint()
        ..color = color
        ..style = PaintingStyle.fill,
      wash: Paint()
        ..color = color.withValues(alpha: color.a * washAlpha)
        ..style = PaintingStyle.fill,
      filled: filled,
    );
    _dispatchGlyph(name, ctx, AppIconPack.alpha);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AlphaVectorPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.pack != pack ||
        oldDelegate.season != season ||
        oldDelegate.color != color ||
        oldDelegate.filled != filled ||
        oldDelegate.strokeWeight != strokeWeight ||
        oldDelegate.washAlpha != washAlpha ||
        oldDelegate.haloAlpha != haloAlpha ||
        oldDelegate.iconScale != iconScale ||
        oldDelegate.strokeCap != strokeCap ||
        oldDelegate.strokeJoin != strokeJoin;
  }
}
