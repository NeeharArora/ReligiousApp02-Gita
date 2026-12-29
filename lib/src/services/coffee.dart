import 'dart:async';

import 'package:flutter/foundation.dart';

import 'price_loader.dart';
import 'shop.dart';

/// The optional thank-you. Nothing in the app depends on it.
class Coffee extends ChangeNotifier {
  Coffee(this.shop) : prices = PriceLoader(shop);

  final Shop shop;
  final PriceLoader prices;

  /// Begins to listen, without holding up the start of the app.
  void start() {
    shop
      ..onChange = refresh
      ..start();
    refresh();
  }

  /// Asks Apple again: at the start, when the app returns to the front and when
  /// Apple reports a change.
  void refresh() => unawaited(prices.refresh());
}
