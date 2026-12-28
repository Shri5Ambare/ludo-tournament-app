// lib/core/theme/collection.dart
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'board_themes.dart';

enum CollectionKind { board, pawns, die }

/// Something a player can win coins for and use in their games.
abstract class Collectible {
  CollectionKind get kind;
  String get id;
  String get label;
  int get price; // coins; 0 is owned from the start
}

extension CollectibleKey on Collectible {
  /// How ownership is saved. Boards came first and keep their bare ids.
  String get key => kind == CollectionKind.board ? id : '${kind.name}:$id';
}

enum PawnShape { pawn, marble, cup, bell, kite, lamp, drum, mountain, cap, king }

/// A set of pieces. Sets change the shape, never the player colours.
class PawnSet implements Collectible {
  final PawnShape shape;
  @override
  final String label;
  @override
  final int price;
  const PawnSet(this.shape, this.label, this.price);

  @override
  CollectionKind get kind => CollectionKind.pawns;
  @override
  String get id => shape.name;

  static const List<PawnSet> all = [
    PawnSet(PawnShape.pawn, 'Wooden', 0),
    PawnSet(PawnShape.marble, 'Marbles', 300),
    PawnSet(PawnShape.cup, 'Chiya', 400),
    PawnSet(PawnShape.bell, 'Bells', 600),
    PawnSet(PawnShape.kite, 'Changa', 800),
    PawnSet(PawnShape.lamp, 'Diyo', 1000),
    PawnSet(PawnShape.drum, 'Madal', 1200),
    PawnSet(PawnShape.mountain, 'Himal', 1500),
    PawnSet(PawnShape.cap, 'Topi', 2000),
    PawnSet(PawnShape.king, 'Raja', 3000),
  ];

  static PawnSet get(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);
}

enum DieTexture { plain, wood, stone, woven }

class DieStyle implements Collectible {
  @override
  final String id;
  @override
  final String label;
  @override
  final int price;
  final Color face; // facing the player
  final Color shade; // turned away
  final Color pip;
  final Color one; // the single pip of the one
  final DieTexture texture;
  const DieStyle(this.id, this.label, this.price,
      {required this.face,
      required this.shade,
      required this.pip,
      required this.one,
      this.texture = DieTexture.plain});

  @override
  CollectionKind get kind => CollectionKind.die;

  static const List<DieStyle> all = [
    DieStyle('ivory', 'Ivory', 0,
        face: Color(0xFFFFFEFA), shade: Color(0xFFB9C4BF), pip: AppColors.ink, one: AppColors.redPlayer),
    DieStyle('crimson', 'Lali', 250,
        face: Color(0xFFD8283F), shade: Color(0xFF7E1424), pip: Color(0xFFFFFEFA), one: Color(0xFFFFD35C)),
    DieStyle('wood', 'Sal wood', 400,
        face: Color(0xFFD39A5B), shade: Color(0xFF7C4E22), pip: Color(0xFF2E1A09), one: Color(0xFF8E1730), texture: DieTexture.wood),
    DieStyle('night', 'Night', 600,
        face: Color(0xFF2A3A66), shade: Color(0xFF0F1730), pip: Color(0xFFFFD35C), one: Color(0xFFFFFEFA)),
    DieStyle('jade', 'Jade', 800,
        face: Color(0xFF7FD0A8), shade: Color(0xFF2B6E50), pip: Color(0xFF0B3A29), one: Color(0xFFFFFEFA), texture: DieTexture.stone),
    DieStyle('marble', 'Marble', 1200,
        face: Color(0xFFF3F3F6), shade: Color(0xFFA3A6B2), pip: Color(0xFF3B3F4E), one: Color(0xFFC96F00), texture: DieTexture.stone),
    DieStyle('brass', 'Brass', 1500,
        face: Color(0xFFF1C65A), shade: Color(0xFF8A5B12), pip: Color(0xFF4A2C05), one: Color(0xFF8E1730)),
    DieStyle('dhaka', 'Dhaka', 2000,
        face: Color(0xFFFBFAF5), shade: Color(0xFFBDB6AC), pip: AppColors.ink, one: AppColors.redPlayer, texture: DieTexture.woven),
  ];

  static DieStyle get(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);
}

/// Everything there is to collect.
class Collection {
  static List<Collectible> of(CollectionKind kind) => switch (kind) {
        CollectionKind.board => [for (final id in BoardThemes.all) BoardThemes.get(id)],
        CollectionKind.pawns => PawnSet.all,
        CollectionKind.die => DieStyle.all,
      };

  static final List<Collectible> all = [
    for (final kind in CollectionKind.values) ...of(kind)
  ];
}
