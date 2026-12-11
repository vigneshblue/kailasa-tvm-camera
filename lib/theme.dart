import 'package:material_ui/material_ui.dart';

/// Colours of ask.nithyananda.ai.
const brandOrange = Color(0xFFFF7200);
const brandOrangeLight = Color(0xFFFF9800);

const brandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [brandOrangeLight, brandOrange],
);

const logo = AssetImage('assets/logo.png');

ThemeData appTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: brandOrange).copyWith(
    primary: brandOrange,
    onPrimary: Colors.white,
    surface: Colors.white,
  ),
  scaffoldBackgroundColor: Colors.white,
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
  ),
);
