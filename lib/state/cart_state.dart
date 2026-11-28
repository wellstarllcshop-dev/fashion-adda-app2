import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../config.dart';
import '../models.dart';
import '../store_api.dart';

class CartState extends ChangeNotifier {
  CartState(this.api);

  final StoreApi api;
  CartData cart = CartData.empty;
  bool busy = false;

  int get count => cart.itemsCount;

  Future<String?> _run(Future<CartData> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      cart = await action();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<String?> refresh() => _run(() => api.cart());

  Future<String?> add(int id, int qty, {List<Map<String, String>>? variation, String? fabmColor, String? fabmSize}) =>
      _run(() => api.addItem(id, qty, variation: variation, fabmColor: fabmColor, fabmSize: fabmSize));

  Future<String?> setQuantity(String key, int qty) =>
      qty <= 0 ? remove(key) : _run(() => api.updateItem(key, qty));

  Future<String?> remove(String key) => _run(() => api.removeItem(key));

  Future<String?> applyCoupon(String code) => _run(() => api.applyCoupon(code));

  Future<String?> removeCoupon(String code) => _run(() => api.removeCoupon(code));

  /// Called after an order is placed on the website.
  Future<void> clearAfterOrder() async {
    try {
      await api.clearCart();
      cart = await api.cart();
    } catch (_) {
      cart = CartData.empty;
    }
    notifyListeners();
  }

  /// URL that loads the app cart into the website session and opens Checkout.
  /// Requires the "Fashion Adda Mobile API Bridge" plugin (v1.1+).
  String checkoutUrl() {
    final items = cart.items
        .map((i) => {
              'id': i.id,
              'q': i.quantity,
              'v': i.variation.map((e) => [e.key, e.value]).toList(),
              'o': {'color': i.fabmColor, 'size': i.fabmSize},
            })
        .toList();
    final payload = base64Url.encode(utf8.encode(jsonEncode({'i': items, 'c': cart.coupons})));
    return Uri.parse(AppConfig.baseUrl).replace(path: '/', queryParameters: {'fa_app_cart': payload}).toString();
  }
}
