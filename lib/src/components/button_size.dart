/// Material 3 Expressive button sizes shared by the split button, button
/// group and icon button.
enum GlassButtonSize {
  extraSmall(32.0, 12.0, 10.0, 13.0, 20.0, 22.0, 4.0, 6.0),
  small(40.0, 16.0, 12.0, 13.0, 20.0, 22.0, 8.0, 6.0),
  medium(56.0, 24.0, 24.0, 15.0, 24.0, 26.0, 8.0, 8.0),
  large(96.0, 48.0, 48.0, 29.0, 32.0, 38.0, 12.0, 12.0),
  extraLarge(136.0, 64.0, 64.0, 43.0, 40.0, 50.0, 16.0, 16.0);

  const GlassButtonSize(
    this.height,
    this.leadingStartPadding,
    this.leadingEndPadding,
    this.trailingPadding,
    this.leadingIconSize,
    this.trailingIconSize,
    this.iconLabelSpacing,
    this.innerCorner,
  );

  final double height;
  final double leadingStartPadding;
  final double leadingEndPadding;
  final double trailingPadding;
  final double leadingIconSize;
  final double trailingIconSize;
  final double iconLabelSpacing;
  final double innerCorner;
}

/// Material 3 Expressive icon button widths: a circle at [standard], a pill
/// either side of it.
enum GlassIconButtonWidth { narrow, standard, wide }

/// Material 3's icon button container width for [size] and [width].
double iconButtonWidthFor(GlassButtonSize size, GlassIconButtonWidth width) {
  switch (width) {
    case GlassIconButtonWidth.standard:
      return size.height;
    case GlassIconButtonWidth.narrow:
      return switch (size) {
        GlassButtonSize.extraSmall => 28.0,
        GlassButtonSize.small => 32.0,
        GlassButtonSize.medium => 48.0,
        GlassButtonSize.large => 64.0,
        GlassButtonSize.extraLarge => 104.0,
      };
    case GlassIconButtonWidth.wide:
      return switch (size) {
        GlassButtonSize.extraSmall => 40.0,
        GlassButtonSize.small => 52.0,
        GlassButtonSize.medium => 72.0,
        GlassButtonSize.large => 128.0,
        GlassButtonSize.extraLarge => 184.0,
      };
  }
}

/// Material 3's icon button icon size for [size].
double iconButtonIconSizeFor(GlassButtonSize size) {
  return switch (size) {
    GlassButtonSize.extraSmall => 20.0,
    GlassButtonSize.small => 24.0,
    GlassButtonSize.medium => 24.0,
    GlassButtonSize.large => 32.0,
    GlassButtonSize.extraLarge => 40.0,
  };
}