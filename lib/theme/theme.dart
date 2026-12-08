// theme/theme.dart
import 'package:forui/forui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// my customized stuff
import 'package:timer_guy/theme/divider_styles.dart';
import 'package:timer_guy/theme/picker_style.dart';
import 'package:timer_guy/theme/text_field_style.dart';

extension ColorsExtension on FColors {
  Color get accent => brightness == Brightness.dark
      ? const Color(0xFF38bdf8) // sky-400
      : const Color(0xFF0284c7); // sky-600
}

/// The app's current theme mode. Defaults to dark.
final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier(ThemeMode.dark);

extension TextExtension on FTypography {
  TextStyle _withMonoFont(TextStyle base, {FontWeight? fontWeight, Color? color}) =>
      base.copyWith(fontFamily: 'IBMPlexMono', height: 0, fontWeight: fontWeight, color: color);

  TextStyle get baseSemibold => _withMonoFont(base, fontWeight: FontWeight.bold);
  TextStyle get lgSemibold => _withMonoFont(lg, fontWeight: FontWeight.bold);
  TextStyle get xlSemibold => _withMonoFont(xl, fontWeight: FontWeight.bold);
  TextStyle get xl3Semibold => _withMonoFont(xl3, fontWeight: FontWeight.bold);
  TextStyle get xl5Semibold => _withMonoFont(xl5, fontWeight: FontWeight.bold);
  TextStyle get smGrey => _withMonoFont(sm, color: Color(0xFFa8a29e)); // stone-400
  TextStyle get smError => _withMonoFont(
    sm,
    fontWeight: FontWeight.bold,
    color: Color(0xFF991b1b), // red-80
  );
}

/// See https://forui.dev/docs/themes#customize-themes for more information.
FThemeData get zincDark {
  const colors = FColors(
    brightness: Brightness.dark,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    barrier: Color(0xFF000000), // black
    background: Color(0xFF000000), // black
    foreground: Color(0xFFf5f5f5), // neutral-100
    primary: Color(0xFFf5f5f5), // neutral-100
    primaryForeground: Color(0xFF262626), // neutral-800
    secondary: Color(0xFF171717), // neutral-900
    secondaryForeground: Color(0xFFa3a3a3), // neutral-400
    muted: Color(0xFF262626), // neutral-800
    mutedForeground: Color(0xFFA1A1AA), //
    destructive: Color(0xFF991b1b), // red-800
    destructiveForeground: Color(0xFFf5f5f5), // neutral-100
    error: Color(0xFF991b1b), // red-800
    errorForeground: Color(0xFFf5f5f5), // neutral-100
    border: Color(0xFF404040), // neutral-700
  );

  return _theme(colors: colors);
}

FThemeData get zincLight => _theme(colors: FThemes.zinc.light.colors);

FThemeData _theme({required FColors colors}) {
  final typography = _typography(colors: colors);
  final style = _style(colors: colors, typography: typography);

  // my customized styles
  final customDividerStyles = dividerStyles(colors: colors, style: style);
  final customTextFieldStyles = textFieldStyle(colors: colors, typography: typography, style: style);
  final customPickerStyles = pickerStyle(colors: colors, style: style, typography: typography);

  return FThemeData(
    colors: colors,
    typography: typography,
    style: style,
    dividerStyles: customDividerStyles,
    textFieldStyle: customTextFieldStyles,
    pickerStyle: customPickerStyles,
  );
}

FTypography _typography({required FColors colors, String defaultFontFamily = 'IBMPlexMono'}) => FTypography(
  xs: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 14, height: 1),
  sm: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 16, height: 1.25),
  base: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 18, height: 1.5),
  lg: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 20, height: 1.75),
  xl: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 22, height: 1.75),
  xl2: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 24, height: 2),
  xl3: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 30, height: 2.25),
  xl4: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 36, height: 2.5),
  xl5: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 48, height: 1),
  xl6: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 60, height: 1),
  xl7: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 72, height: 1),
  xl8: TextStyle(color: colors.foreground, fontFamily: defaultFontFamily, fontSize: 96, height: 1),
);

FStyle _style({required FColors colors, required FTypography typography}) => FStyle(
  formFieldStyle: FFormFieldStyle.inherit(colors: colors, typography: typography),
  focusedOutlineStyle: FFocusedOutlineStyle(
    color: colors.primary,
    borderRadius: const BorderRadius.all(Radius.circular(8)),
  ),
  iconStyle: IconThemeData(color: colors.primary, size: 20),
  tappableStyle: FTappableStyle(),
  borderRadius: const FLerpBorderRadius.all(Radius.circular(8), min: 24),
  borderWidth: 1,
  pagePadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
  shadow: const [BoxShadow(color: Color(0x0d000000), offset: Offset(0, 1), blurRadius: 2)],
);
