/// Responsive layout rules (SPEC.md §6.5). Based on the width available to
/// the screen, so the same code serves phones, tablets and desktop browsers.
enum ScreenSize { compact, medium, expanded }

class Breakpoints {
  Breakpoints._();

  /// Tablets / small browser windows start here.
  static const double medium = 600;

  /// Desktop browsers start here.
  static const double expanded = 1024;

  static ScreenSize of(double width) => width >= expanded
      ? ScreenSize.expanded
      : width >= medium
      ? ScreenSize.medium
      : ScreenSize.compact;

  /// Narrowest an employee card may get before we drop a column.
  static const double minCardWidth = 340;

  /// Employee cards per row on the list screen: as many as fit at
  /// [minCardWidth], between 1 (phones) and 3 (desktop).
  static int listColumns(double width) {
    final content = width < contentMaxWidth(width)
        ? width
        : contentMaxWidth(width);
    return (content / minCardWidth).floor().clamp(1, 3);
  }

  /// Content is centred and capped at this width so lines stay readable.
  static double contentMaxWidth(double width) => switch (of(width)) {
    ScreenSize.compact => double.infinity,
    ScreenSize.medium => 1000,
    ScreenSize.expanded => 1280,
  };

  /// Horizontal page padding.
  static double pagePadding(double width) =>
      of(width) == ScreenSize.compact ? 16 : 24;

  /// Detail and Add screens switch to two columns from here.
  static bool twoPane(double width) => width >= 900;
}
