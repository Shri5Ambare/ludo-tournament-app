// lib/core/theme/board_themes.dart
import 'package:flutter/material.dart';

/// A cloth the board is woven on. Pawn colours never change between cloths, so
/// players always recognise their side.
class BoardThemeData {
  final String id;
  final String label;
  final int price; // coins; 0 is owned from the start
  final Color cloth; // path squares and yard panels
  final Color line; // seams between squares
  final Color mark; // safe-square stars
  final Color hem; // border background
  final List<Color> threads; // three threads of the border weave

  const BoardThemeData({
    required this.id,
    required this.label,
    required this.price,
    required this.cloth,
    required this.line,
    required this.mark,
    required this.hem,
    required this.threads,
  });
}

class BoardThemes {
  static const String classic = 'classic';
  static const String playful = 'playful';
  static const String neon = 'neon';
  static const String royal = 'royal';
  static const String forest = 'forest';
  static const String diwali = 'diwali';

  static const List<String> all = [classic, playful, forest, royal, diwali, neon];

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
  };

  static BoardThemeData get(String id) => themes[id] ?? themes[classic]!;
}
