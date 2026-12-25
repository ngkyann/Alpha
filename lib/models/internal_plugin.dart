import '../widgets/alpha_icons.dart';

/// Scope distinguishes built-in Alpha orchestrator plugins from future
/// third-party external plugins (`v1.3+`).
enum PluginScope { internal }

/// Functional category for grouping plugins inside Module → Plugins.
enum PluginCategory { rules, tools, context, system }

/// Immutable registry entry describing an internal Alpha plugin.
class InternalPluginDefinition {
  final String id;
  final PluginScope scope;
  final PluginCategory category;
  final AlphaGlyph icon;
  final String titleVi;
  final String titleEn;
  final String descriptionVi;
  final String descriptionEn;
  final bool defaultEnabled;
  final bool supportsToggle;
  final bool configurable;

  const InternalPluginDefinition({
    required this.id,
    this.scope = PluginScope.internal,
    required this.category,
    required this.icon,
    required this.titleVi,
    required this.titleEn,
    required this.descriptionVi,
    required this.descriptionEn,
    this.defaultEnabled = true,
    this.supportsToggle = true,
    this.configurable = false,
  });

  String title({required bool isVi}) => isVi ? titleVi : titleEn;

  String description({required bool isVi}) =>
      isVi ? descriptionVi : descriptionEn;
}
