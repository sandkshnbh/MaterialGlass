/// The FAB's closed size, shared by the floating toolbar and the FAB menu.
/// Whatever the size, the FAB menu morphs into the same 56dp close circle,
/// anchored to its top-end corner, which is where the items come out of.
enum GlassFabSize {
  baseline(56.0, 16.0, 24.0),
  medium(80.0, 20.0, 28.0),
  large(96.0, 28.0, 36.0);

  const GlassFabSize(this.containerSize, this.corner, this.iconSize);

  final double containerSize;
  final double corner;
  final double iconSize;
}
