import 'package:flutter/material.dart';

/// Uses the space available to the catalog, including beside the category rail.
class CatalogLayout {
  CatalogLayout(double width, TextScaler scaler)
    : columns = scaler.scale(16) >= 24 && width < 360
          ? 1
          : width < 600
          ? 2
          : width < 900
          ? 3
          : width < 1100
          ? 4
          : 5,
      gap = width < 280
          ? 6
          : width < 600
          ? 10
          : 16,
      titleHeight = scaler.scale(12) * 1.35 * 2 + 2,
      priceHeight = scaler.scale(15) * 1.4,
      detailHeight = scaler.scale(10) * 1.4 + 2 {
    cardWidth = (width - gap * (columns - 1)) / columns;
  }
  final int columns;
  final double gap, titleHeight, priceHeight, detailHeight;
  late final double cardWidth;
  double get extent =>
      cardWidth / 1.35 + titleHeight + priceHeight + detailHeight * 2 + 8;
}
