import '../widgets/alpha_icons.dart';

/// Quick-access connector bookmark stored locally inside Module → Link.
///
/// Alpha does not fake OAuth sessions — each entry is a transparent user-managed
/// `http`/`https` link.
class ModuleLink {
  final String id;
  final String name;
  final String url;
  final String note;
  final String category;
  final String iconName;
  final bool pinned;
  final bool isPreset;

  const ModuleLink({
    required this.id,
    required this.name,
    required this.url,
    this.note = '',
    this.category = 'custom',
    this.iconName = 'link',
    this.pinned = false,
    this.isPreset = false,
  });

  AlphaGlyph get icon => switch (iconName) {
    'hub' => AlphaIcons.hub,
    'play' => AlphaIcons.play,
    'tag' => AlphaIcons.tag,
    'code' => AlphaIcons.code,
    'storage' => AlphaIcons.storage,
    'webSearch' => AlphaIcons.webSearch,
    'book' => AlphaIcons.book,
    _ => AlphaIcons.link,
  };

  String get hostLabel {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return url;
    return uri.host.replaceFirst(RegExp(r'^www\.'), '');
  }

  ModuleLink copyWith({
    String? name,
    String? url,
    String? note,
    String? category,
    String? iconName,
    bool? pinned,
    bool? isPreset,
  }) {
    return ModuleLink(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      note: note ?? this.note,
      category: category ?? this.category,
      iconName: iconName ?? this.iconName,
      pinned: pinned ?? this.pinned,
      isPreset: isPreset ?? this.isPreset,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'url': url,
    'note': note,
    'category': category,
    'iconName': iconName,
    'pinned': pinned,
    'isPreset': isPreset,
  };

  factory ModuleLink.fromMap(Map<String, dynamic> map) {
    return ModuleLink(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      url: (map['url'] ?? '').toString(),
      note: (map['note'] ?? '').toString(),
      category: (map['category'] ?? 'custom').toString(),
      iconName: (map['iconName'] ?? 'link').toString(),
      pinned: map['pinned'] == true,
      isPreset: map['isPreset'] == true,
    );
  }
}
