import 'package:flutter/material.dart';

const kBg = Color(0xFF0E1016);
const kPanel = Color(0xFF151822);
const kCard = Color(0xFF1C2030);
const kLine = Color(0xFF2B3145);
const kText = Color(0xFFE9ECF4);
const kMute = Color(0xFF8F98AE);
const kAccent = Color(0xFF4F8CFF);
const kOk = Color(0xFF3ECF8E);
const kBad = Color(0xFFFF6B6B);
const kWarn = Color(0xFFF5B942);

ThemeData buildTheme() => ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: kBg,
      colorScheme: const ColorScheme.dark(primary: kAccent, surface: kCard),
      appBarTheme: const AppBarTheme(backgroundColor: kPanel, elevation: 0),
    );

BoxDecoration cardDeco() => BoxDecoration(
      color: kCard,
      border: Border.all(color: kLine),
      borderRadius: BorderRadius.circular(14),
    );
