import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';
import 'util.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class PagedProducts {
  const PagedProducts({required this.items, required this.total, required this.totalPages});
  final List<Product> items;
  final int total;
  final int totalPages;
}

/// Talks to the WooCommerce Store API (public catalog + guest cart).
/// The cart is kept with the `Cart-Token` header, so no cookies / secrets are needed.
class StoreApi {
  StoreApi(this._prefs) {
    _cartToken = _prefs.getString('cart_token');
    _nonce = _prefs.getString('cart_nonce');
  }

  final SharedPreferences _prefs;
  final http.Client _client = http.Client();
  String? _cartToken;
  String? _nonce;

  // Small response cache: the app paints from it instantly, then refreshes from the network.
  final Map<String, String> _mem = {};
  String? _peek(String url) => _mem[url] ?? _prefs.getString('c_$url');
  void _store(String url, String body) {
    _mem[url] = body;
    _prefs.setString('c_$url', body);
  }

  Map<String, String> _headers(bool json) => {
        'Accept': 'application/json',
        'User-Agent': 'Mozilla/5.0 (Linux; Android) ${AppConfig.uaSuffix}',
        if (json) 'Content-Type': 'application/json',
        if (_cartToken != null) 'Cart-Token': _cartToken!,
        if (_nonce != null) 'Nonce': _nonce!,
      };

  Future<http.Response> _request(String method, String url, {Map<String, dynamic>? body, bool retry = true, int timeoutSec = 25}) async {
    http.Response res;
    try {
      final req = http.Request(method, Uri.parse(url));
      req.headers.addAll(_headers(body != null));
      if (body != null) req.body = jsonEncode(body);
      final streamed = await _client.send(req).timeout(Duration(seconds: timeoutSec));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('Connection timed out. Please try again.');
    } catch (_) {
      throw ApiException('No internet connection.');
    }

    final token = res.headers['cart-token'];
    if (token != null && token.isNotEmpty && token != _cartToken) {
      _cartToken = token;
      await _prefs.setString('cart_token', token);
    }
    final nonce = res.headers['nonce'] ?? res.headers['x-wc-store-api-nonce'];
    if (nonce != null && nonce.isNotEmpty && nonce != _nonce) {
      _nonce = nonce;
      await _prefs.setString('cart_nonce', nonce);
    }

    if (retry && (res.statusCode == 401 || res.statusCode == 403) && url.contains('/cart')) {
      _nonce = null;
      await _prefs.remove('cart_nonce');
      if (res.body.contains('cart_token')) {
        _cartToken = null;
        await _prefs.remove('cart_token');
      }
      await _request('GET', '${AppConfig.storeApi}/cart', retry: false);
      return _request(method, url, body: body, retry: false);
    }
    return res;
  }

  dynamic _decode(http.Response res) {
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (data == null) throw ApiException('Unexpected response from the server.', res.statusCode);
      return data;
    }
    var msg = 'Something went wrong (${res.statusCode}).';
    if (data is Map && data['message'] is String) msg = decodeHtml(data['message'] as String);
    throw ApiException(msg, res.statusCode);
  }

  // ---------------------------------------------------------------- catalog

  String _productsUrl({int page = 1, int perPage = 20, String? search, int? category, String orderby = 'date', String order = 'desc', bool onSale = false}) {
    final q = <String, String>{'page': '$page', 'per_page': '$perPage', 'orderby': orderby, 'order': order};
    if (search != null && search.trim().isNotEmpty) q['search'] = search.trim();
    if (category != null) q['category'] = '$category';
    if (onSale) q['on_sale'] = 'true';
    return Uri.parse('${AppConfig.storeApi}/products').replace(queryParameters: q).toString();
  }

  List<Product> _productsFromList(List list) {
    final items = <Product>[];
    for (final e in list) {
      if (e is Map) items.add(Product.fromJson(Map<String, dynamic>.from(e)));
    }
    return items;
  }

  /// Last saved first page (for an instant paint while the network refreshes). null = nothing saved yet.
  List<Product>? peekProducts({int page = 1, int perPage = 20, String? search, int? category, String orderby = 'date', String order = 'desc', bool onSale = false}) {
    final raw = _peek(_productsUrl(page: page, perPage: perPage, search: search, category: category, orderby: orderby, order: order, onSale: onSale));
    if (raw == null) return null;
    try {
      return _productsFromList(jsonDecode(raw) as List);
    } catch (_) {
      return null;
    }
  }

  Future<PagedProducts> products({
    int page = 1,
    int perPage = 20,
    String? search,
    int? category,
    String orderby = 'date',
    String order = 'desc',
    bool onSale = false,
  }) async {
    final url = _productsUrl(page: page, perPage: perPage, search: search, category: category, orderby: orderby, order: order, onSale: onSale);
    final res = await _request('GET', url);
    final list = _decode(res) as List;
    final items = _productsFromList(list);
    if (page == 1 && perPage <= 12 && (search ?? '').trim().isEmpty) _store(url, utf8.decode(res.bodyBytes));
    return PagedProducts(
      items: items,
      total: int.tryParse(res.headers['x-wp-total'] ?? '') ?? items.length,
      totalPages: int.tryParse(res.headers['x-wp-totalpages'] ?? '') ?? 1,
    );
  }

  // ---- AI chat (bridge plugin v1.4.0+)
  String? chatHistory() => _prefs.getString('chat_history');
  Future<void> saveChatHistory(String json) => _prefs.setString('chat_history', json);

  Future<ChatReply> chat(List<Map<String, String>> messages) async {
    final res = await _request('POST', '${AppConfig.bridgeApi}/chat', body: {'messages': messages}, timeoutSec: 60);
    final data = _decode(res);
    final map = data is Map ? data : <String, dynamic>{};
    final prods = <ChatProduct>[];
    if (map['products'] is List) {
      for (final e in map['products'] as List) {
        if (e is Map) prods.add(ChatProduct.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return ChatReply('${map['reply'] ?? ''}', prods, handoff: map['handoff'] == true);
  }

  /// Products for saved ids (wishlist / recently viewed). Order is kept; missing products are skipped.
  Future<List<Product>> productsByIds(List<int> ids) async {
    final take = ids.take(20).toList();
    final res = await Future.wait<Product?>(take.map<Future<Product?>>((id) async {
      try {
        return await product(id, options: false);
      } catch (_) {
        return null;
      }
    }));
    return res.whereType<Product>().toList();
  }

  Future<dynamic> _options(int id) async {
    final url = '${AppConfig.bridgeApi}/product-options/$id';
    try {
      // time stamp: a CDN / cache plugin must not answer with an old (empty) copy
      final r = await _request('GET', '$url?t=${DateTime.now().millisecondsSinceEpoch}');
      final d = _decode(r);
      if (d is Map) _store(url, utf8.decode(r.bodyBytes));
      return d;
    } catch (_) {
      // offline / server hiccup: use the last options we saw for this product
      final raw = _peek(url);
      if (raw != null) {
        try {
          return jsonDecode(raw);
        } catch (_) {}
      }
      return null;
    }
  }

  /// [options] = also load the marketplace Color / Size options (not needed for a variation).
  Future<Product> product(int id, {bool options = true}) async {
    final fOpt = options ? _options(id) : Future<dynamic>.value(null); // runs in parallel
    final res = await _request('GET', '${AppConfig.storeApi}/products/$id');
    final data = Map<String, dynamic>.from(_decode(res) as Map);
    final opt = await fOpt;
    if (opt is Map) data['fabm_options'] = opt;
    return Product.fromJson(data);
  }

  List<Category> _catsFromList(List data) {
    final out = <Category>[];
    for (final e in data) {
      if (e is Map) out.add(Category.fromJson(Map<String, dynamic>.from(e)));
    }
    return out;
  }

  List<Category>? peekCategories() {
    final raw = _peek('${AppConfig.bridgeApi}/categories');
    if (raw == null) return null;
    try {
      final out = _catsFromList(jsonDecode(raw) as List);
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    }
  }

  Future<List<Category>> categories() async {
    // Bridge plugin (v1.2.2+) fills missing category images from the category's products.
    final bridge = '${AppConfig.bridgeApi}/categories';
    try {
      final r = await _request('GET', bridge);
      final data = _decode(r);
      if (data is List && data.isNotEmpty) {
        final out = _catsFromList(data);
        if (out.isNotEmpty) {
          _store(bridge, utf8.decode(r.bodyBytes));
          return out;
        }
      }
    } catch (_) {}
    final res = await _request('GET', '${AppConfig.storeApi}/products/categories?per_page=100');
    return _catsFromList(_decode(res) as List);
  }

  SiteConfig? peekSiteConfig() {
    final raw = _peek('${AppConfig.bridgeApi}/config');
    if (raw == null) return null;
    try {
      return SiteConfig.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  Future<SiteConfig> siteConfig() async {
    final url = '${AppConfig.bridgeApi}/config';
    final res = await _request('GET', url);
    final cfg = SiteConfig.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
    _store(url, utf8.decode(res.bodyBytes));
    return cfg;
  }

  // ------------------------------------------------------------------- cart

  Future<CartData> cart() async {
    final res = await _request('GET', '${AppConfig.storeApi}/cart');
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<CartData> addItem(int id, int quantity, {List<Map<String, String>>? variation, String? fabmColor, String? fabmSize}) async {
    final body = <String, dynamic>{'id': id, 'quantity': quantity};
    if (variation != null && variation.isNotEmpty) body['variation'] = variation;
    if ((fabmColor ?? '').isNotEmpty || (fabmSize ?? '').isNotEmpty) {
      body['fashion_adda_options'] = {'color': fabmColor ?? '', 'size': fabmSize ?? ''};
    }
    final res = await _request('POST', '${AppConfig.storeApi}/cart/add-item', body: body);
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<CartData> updateItem(String key, int quantity) async {
    final res = await _request('POST', '${AppConfig.storeApi}/cart/update-item', body: {'key': key, 'quantity': quantity});
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<CartData> removeItem(String key) async {
    final res = await _request('POST', '${AppConfig.storeApi}/cart/remove-item', body: {'key': key});
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<CartData> applyCoupon(String code) async {
    final res = await _request('POST', '${AppConfig.storeApi}/cart/apply-coupon', body: {'code': code});
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<CartData> removeCoupon(String code) async {
    final res = await _request('POST', '${AppConfig.storeApi}/cart/remove-coupon', body: {'code': code});
    return CartData.fromJson(Map<String, dynamic>.from(_decode(res) as Map));
  }

  Future<void> clearCart() async {
    await _request('DELETE', '${AppConfig.storeApi}/cart/items');
  }
}
