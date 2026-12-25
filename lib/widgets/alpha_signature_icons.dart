import 'package:flutter/material.dart';

import 'alpha_icons.dart';

/// Backward-compatible named constructors for Alpha's 13 signature glyphs,
/// delegating directly to the unified pure-Dart `AlphaIcon` vector system so
/// there is only one single source of truth for geometry and stroke weights.
enum AlphaSignatureGlyph {
  autoAi(AlphaGlyph.autoAi),
  localAi(AlphaGlyph.localAi),
  send(AlphaGlyph.send),
  stop(AlphaGlyph.stop),
  branch(AlphaGlyph.branch),
  abCompare(AlphaGlyph.abCompare),
  compress(AlphaGlyph.compress),
  aiControls(AlphaGlyph.aiControls),
  sidebarToggle(AlphaGlyph.sidebarToggle),
  newChat(AlphaGlyph.newChat),
  freeKey(AlphaGlyph.freeKey),
  paidKey(AlphaGlyph.paidKey),
  chatBubble(AlphaGlyph.chatBubble);

  final AlphaGlyph vectorGlyph;
  const AlphaSignatureGlyph(this.vectorGlyph);
}

class AlphaSignatureIcon extends StatelessWidget {
  final AlphaSignatureGlyph glyph;
  final double? size;
  final Color? color;
  final bool filled;
  final double? strokeWeight;
  final String? semanticLabel;

  const AlphaSignatureIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  });

  const AlphaSignatureIcon.autoAi({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.autoAi;

  const AlphaSignatureIcon.localAi({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.localAi;

  const AlphaSignatureIcon.send({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight = 1.9,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.send;

  const AlphaSignatureIcon.stop({
    super.key,
    this.size,
    this.color,
    this.filled = true,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.stop;

  const AlphaSignatureIcon.branch({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.branch;

  const AlphaSignatureIcon.abCompare({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.abCompare;

  const AlphaSignatureIcon.compress({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.compress;

  const AlphaSignatureIcon.aiControls({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.aiControls;

  const AlphaSignatureIcon.sidebarToggle({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.sidebarToggle;

  const AlphaSignatureIcon.newChat({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.newChat;

  const AlphaSignatureIcon.freeKey({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.freeKey;

  const AlphaSignatureIcon.paidKey({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.paidKey;

  const AlphaSignatureIcon.chatBubble({
    super.key,
    this.size,
    this.color,
    this.filled = false,
    this.strokeWeight,
    this.semanticLabel,
  }) : glyph = AlphaSignatureGlyph.chatBubble;

  @override
  Widget build(BuildContext context) {
    return AlphaIcon(
      glyph.vectorGlyph,
      size: size,
      color: color,
      filled: filled,
      strokeWeight: strokeWeight,
      semanticLabel: semanticLabel,
    );
  }
}
