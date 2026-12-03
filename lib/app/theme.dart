import 'package:flutter/material.dart';

/// 흰 배경 + 회색 텍스트 위계 + 포인트 1색. 빨강은 연체 표시에만.
class AppColors {
  const AppColors._();

  static const background = Color(0xFFFFFFFF);
  static const point = Color(0xFF0C874D); // 로고 초록
  static const text = Color(0xFF191F28);
  static const textSecondary = Color(0xFF4E5968);
  static const textTertiary = Color(0xFF8B95A1);
  static const textDisabled = Color(0xFFB0B8C1);
  static const divider = Color(0xFFE5E8EB);
  static const fill = Color(0xFFF2F4F6);
  static const overdue = Color(0xFFE5484D);
}

class AppTheme {
  const AppTheme._();

  static const fontFamily = 'Pretendard';
  static const maxContentWidth = 640.0;

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.point,
      onPrimary: Colors.white,
      secondary: AppColors.point,
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textTertiary,
      outline: AppColors.divider,
      outlineVariant: AppColors.divider,
      error: AppColors.overdue,
      surfaceTint: Colors.transparent,
    );

    const base = TextStyle(
      fontFamily: fontFamily,
      color: AppColors.text,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.2,
      height: 1.4,
    );
    final semi = base.copyWith(fontWeight: FontWeight.w600);

    final textTheme = TextTheme(
      headlineSmall: semi.copyWith(fontSize: 22),
      titleLarge: semi.copyWith(fontSize: 20),
      titleMedium: semi.copyWith(fontSize: 17),
      titleSmall: semi.copyWith(fontSize: 15),
      bodyLarge: base.copyWith(fontSize: 16),
      bodyMedium: base.copyWith(fontSize: 15),
      bodySmall: base.copyWith(fontSize: 13, color: AppColors.textTertiary),
      labelLarge: semi.copyWith(fontSize: 15),
      labelMedium: base.copyWith(fontSize: 13, color: AppColors.textSecondary),
      labelSmall: base.copyWith(fontSize: 12, color: AppColors.textTertiary),
    );

    const inputBorder = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.divider),
      borderRadius: BorderRadius.zero,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.fill,
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 0.5,
        space: 0.5,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: semi.copyWith(fontSize: 18),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.point),
        ),
        labelStyle: base.copyWith(color: AppColors.textTertiary),
        floatingLabelStyle: base.copyWith(color: AppColors.textSecondary),
        hintStyle: base.copyWith(color: AppColors.textDisabled),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.point,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.fill,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: semi.copyWith(fontSize: 16),
          elevation: 0,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.point,
          textStyle: semi.copyWith(fontSize: 15),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.text,
        contentTextStyle: base.copyWith(color: Colors.white, fontSize: 14),
        actionTextColor: Colors.white,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: semi.copyWith(fontSize: 17),
        contentTextStyle: base.copyWith(
          fontSize: 15,
          color: AppColors.textSecondary,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        textStyle: base.copyWith(fontSize: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.divider, width: 0.5),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.textTertiary,
      ),
    );
  }
}
