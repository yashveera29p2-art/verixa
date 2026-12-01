import 'dart:ui' show Color;

/// Ink colours for exported resumes (PDF and DOCX). Resumes use formal,
/// print-safe colours instead of the app's green: black and grey for
/// Classic, navy blue for Modern, dark slate for Compact.
abstract final class ResumePalette {
  /// Body text and Classic headings.
  static const black = Color(0xFF151515);

  /// Dates, subheadings and contact lines.
  static const grey = Color(0xFF555B61);

  /// Thin rules and tag borders.
  static const rule = Color(0xFFC4C8CC);

  /// Modern: name, headings and bullets.
  static const navy = Color(0xFF1F3A5F);

  /// Modern: skill tag fill.
  static const navyTint = Color(0xFFE9EEF5);

  /// Compact: side headings and the headline.
  static const slate = Color(0xFF34495E);
}
