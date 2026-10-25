/// How far below the top of a line of writing the grid's own line
/// falls.
///
/// Text sits in lines exactly one [lineHeight] tall, but the first of
/// them starts at the padding above it rather than on a line of the
/// grid, so the two are offset against each other — by the same amount
/// in every line, since they are all the same height. Anything that
/// has to meet the grid rather than the letters is drawn against this.
double gridOffsetInLine({
  required double paddingAboveTheFirstLine,
  required int lineHeight,
}) {
  final overshoot = paddingAboveTheFirstLine % lineHeight;
  return overshoot == 0 ? lineHeight.toDouble() : lineHeight - overshoot;
}
