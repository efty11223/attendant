import 'package:flutter/material.dart';

class AppThemes {
  static const crPrimary = Color(0xFF496962);
  static const crSecondary = Color(0xFF454851);
  static const crBackground = Color(0xFFF4F7F6);
  static const crSurface = Colors.white;

  static const teacherPrimary = Color(0xFF56403C);
  static const teacherSecondary = Color(0xFFBEA96B);
  static const teacherBackground = Color(0xFFE1DAD8);
  static const teacherSurface = Color(0xFFE9E2E0);

  static Widget cr(BuildContext context, Widget child) {
    return Theme(
      data: _buildTheme(
        Theme.of(context),
        primary: crPrimary,
        secondary: crSecondary,
        background: crBackground,
        surface: crSurface,
        outline: const Color(0xFFAAB9B4),
      ),
      child: child,
    );
  }

  static Widget teacher(BuildContext context, Widget child) {
    return Theme(
      data: _buildTheme(
        Theme.of(context),
        primary: teacherPrimary,
        secondary: teacherSecondary,
        background: teacherBackground,
        surface: teacherSurface,
        outline: const Color(0xFFB8A7A2),
      ),
      child: child,
    );
  }

  static ThemeData _buildTheme(
    ThemeData base, {
    required Color primary,
    required Color secondary,
    required Color background,
    required Color surface,
    required Color outline,
  }) {
    final borderRadius = BorderRadius.circular(12);
    final shape = RoundedRectangleBorder(borderRadius: borderRadius);
    final colorScheme = ColorScheme.fromSeed(seedColor: primary).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      secondary: secondary,
      onSecondary: Colors.white,
      surface: surface,
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: BorderSide(color: outline),
    );

    return base.copyWith(
      colorScheme: colorScheme,
      primaryColor: primary,
      scaffoldBackgroundColor: background,
      cardColor: surface,
      dividerColor: outline.withValues(alpha: 0.45),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      drawerTheme: base.drawerTheme.copyWith(backgroundColor: background),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: surface,
        shape: shape,
      ),
      iconTheme: base.iconTheme.copyWith(color: primary),
      listTileTheme: base.listTileTheme.copyWith(iconColor: primary),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: surface,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: primary, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: shape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: primary),
          minimumSize: const Size(0, 48),
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: primary),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: secondary.withValues(alpha: 0.25),
        selectionHandleColor: primary,
      ),
    );
  }
}
