// lib/core/theme/board_themes.dart
import 'package:flutter/material.dart';
import '../../widgets/ui/pawn.dart' show Emblem;
import 'collection.dart';

/// A cloth the board is woven on. Pawn colours never change between cloths, so
/// players always recognise their side.
class BoardThemeData implements Collectible {
  @override
  final String id;
  @override
  final String label;
  @override
  final int price;
  final Color cloth; // path squares and yard panels
  final Color line; // seams between squares
  final Color mark; // safe-square stars
  final Color hem; // border background
  final List<Color> threads; // three threads of the border weave
  final Emblem? emblem; // woven into the middle of each yard
  final Color emblemColor;

  const BoardThemeData({
    required this.id,
    required this.label,
    required this.price,
    required this.cloth,
    required this.line,
    required this.mark,
    required this.hem,
    required this.threads,
    this.emblem,
    this.emblemColor = const Color(0xFF8E1730),
  });

  @override
  CollectionKind get kind => CollectionKind.board;
}

class BoardThemes {
  static const String classic = 'classic';
  static const String playful = 'playful';
  static const String neon = 'neon';
  static const String royal = 'royal';
  static const String forest = 'forest';
  static const String diwali = 'diwali';
  static const String dashain = 'dashain';
  static const String holi = 'holi';
  static const String chhath = 'chhath';
  static const String losar = 'losar';

  static const List<String> all = [
    classic, playful, forest, royal, diwali, neon,
    dashain, holi, chhath, losar,
  ];

  static const Map<String, BoardThemeData> themes = {
    classic: BoardThemeData(
      id: classic,
      label: 'Dhaka',
      price: 0,
      cloth: Color(0xFFFBFAF5),
      line: Color(0xFFBFC9C4),
      mark: Color(0xFF7E908D),
      hem: Color(0xFF8E1730),
      threads: [Color(0xFFFFA42B), Color(0xFFFBFAF5), Color(0xFF11292D)],
    ),
    playful: BoardThemeData(
      id: playful,
      label: 'Sayapatri',
      price: 200,
      cloth: Color(0xFFFFF4D9),
      line: Color(0xFFE2C78B),
      mark: Color(0xFFB98A2C),
      hem: Color(0xFFE8740C),
      threads: [Color(0xFFFFD35C), Color(0xFF7A2A05), Color(0xFFFFF4D9)],
      emblem: Emblem.flower,
      emblemColor: Color(0xFFE8740C),
    ),
    forest: BoardThemeData(
      id: forest,
      label: 'Terai',
      price: 250,
      cloth: Color(0xFFEAF2DD),
      line: Color(0xFFB4C99B),
      mark: Color(0xFF6C8A50),
      hem: Color(0xFF214D2C),
      threads: [Color(0xFFB7D66B), Color(0xFFEAF2DD), Color(0xFFE8740C)],
    ),
    royal: BoardThemeData(
      id: royal,
      label: 'Durbar',
      price: 300,
      cloth: Color(0xFFF1E9F2),
      line: Color(0xFFC9B5CC),
      mark: Color(0xFF8D6E92),
      hem: Color(0xFF3C1A4A),
      threads: [Color(0xFFE3B448), Color(0xFFC05A9A), Color(0xFFF1E9F2)],
    ),
    diwali: BoardThemeData(
      id: diwali,
      label: 'Tihar',
      price: 350,
      cloth: Color(0xFFFFE9E0),
      line: Color(0xFFE5B7A5),
      mark: Color(0xFFB4694D),
      hem: Color(0xFF5A1033),
      threads: [Color(0xFFFFC43D), Color(0xFFFF6B4A), Color(0xFF3FB8AF)],
      emblem: Emblem.lamp,
      emblemColor: Color(0xFFB4502E),
    ),
    neon: BoardThemeData(
      id: neon,
      label: 'Night market',
      price: 500,
      cloth: Color(0xFF23304A),
      line: Color(0xFF41527A),
      mark: Color(0xFF9DB2E3),
      hem: Color(0xFF10182B),
      threads: [Color(0xFF46E0C8), Color(0xFFFF5FA2), Color(0xFFFFD35C)],
    ),
    // Festivals
    dashain: BoardThemeData(
      id: dashain,
      label: 'Dashain',
      price: 800,
      cloth: Color(0xFFFFF1EC),
      line: Color(0xFFE3B3A6),
      mark: Color(0xFFB5122B),
      hem: Color(0xFFB5122B),
      threads: [Color(0xFF9CCB3B), Color(0xFFFFF1EC), Color(0xFFFFC43D)],
      emblem: Emblem.kite,
      emblemColor: Color(0xFFB5122B),
    ),
    holi: BoardThemeData(
      id: holi,
      label: 'Holi',
      price: 1000,
      cloth: Color(0xFFFFFBFD),
      line: Color(0xFFDCC3E2),
      mark: Color(0xFF7B3FC4),
      hem: Color(0xFF5B2A9A),
      threads: [Color(0xFFFF5FA8), Color(0xFFFFC52E), Color(0xFF2ED0C3)],
      emblem: Emblem.splash,
    ),
    chhath: BoardThemeData(
      id: chhath,
      label: 'Chhath',
      price: 1200,
      cloth: Color(0xFFFFEFD2),
      line: Color(0xFFE5BE86),
      mark: Color(0xFFD9620E),
      hem: Color(0xFF12406B),
      threads: [Color(0xFFFF9A2E), Color(0xFFFFE08A), Color(0xFF6FC3E8)],
      emblem: Emblem.sun,
      emblemColor: Color(0xFFF07F13),
    ),
    losar: BoardThemeData(
      id: losar,
      label: 'Losar',
      price: 1500,
      cloth: Color(0xFFEAF3FB),
      line: Color(0xFFB3C9DD),
      mark: Color(0xFF2C6CA8),
      hem: Color(0xFF134E3A),
      threads: [Color(0xFFFFD35C), Color(0xFFFFFFFF), Color(0xFFE8455A)],
      emblem: Emblem.blossom,
      emblemColor: Color(0xFFD64C86),
    ),
  };

  static BoardThemeData get(String id) => themes[id] ?? themes[classic]!;
}
