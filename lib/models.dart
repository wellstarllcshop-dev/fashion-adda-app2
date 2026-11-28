import 'config.dart';
import 'util.dart';

class Category {
  const Category({required this.id, required this.name, required this.slug, required this.count, required this.image, required this.parent});
  final int id;
  final String name;
  final String slug;
  final int count;
  final String image;
  final int parent;

  factory Category.fromJson(Map<String, dynamic> j) {
    final img = j['image'];
    return Category(
      id: (j['id'] as num).toInt(),
      name: decodeHtml('${j['name'] ?? ''}'),
      slug: '${j['slug'] ?? ''}',
      count: (j['count'] as num?)?.toInt() ?? 0,
      image: img is Map ? '${img['src'] ?? ''}' : (img is String ? img : ''),
      parent: (j['parent'] as num?)?.toInt() ?? 0,
    );
  }
}

class AttributeTerm {
  const AttributeTerm({required this.name, required this.slug});
  final String name;
  final String slug;
}

class ProductAttribute {
  const ProductAttribute({required this.name, required this.terms, required this.forVariations});
  final String name;
  final List<AttributeTerm> terms;
  final bool forVariations;

  factory ProductAttribute.fromJson(Map<String, dynamic> j) {
    final terms = <AttributeTerm>[];
    final raw = j['terms'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          terms.add(AttributeTerm(name: decodeHtml('${e['name'] ?? ''}'), slug: '${e['slug'] ?? ''}'));
        }
      }
    }
    return ProductAttribute(
      name: decodeHtml('${j['name'] ?? ''}'),
      terms: terms,
      forVariations: j['has_variations'] == true,
    );
  }
}

class Variation {
  const Variation({required this.id, required this.attrs});
  final int id;
  final Map<String, String> attrs; // attribute name (lower-case) -> value slug ('' = any)
}

class FabmColor {
  const FabmColor({required this.name, required this.hex, required this.image});
  final String name;
  final String hex;
  final String image;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.permalink,
    required this.type,
    required this.onSale,
    required this.inStock,
    required this.price,
    required this.regularPrice,
    required this.symbol,
    required this.minPrice,
    required this.maxPrice,
    required this.images,
    required this.categoryNames,
    required this.categoryIds,
    required this.shortDescription,
    required this.description,
    required this.rating,
    required this.reviewCount,
    required this.sku,
    required this.attributes,
    required this.variations,
    this.fabmSizes = const [],
    this.fabmColors = const [],
  });

  final int id;
  final String name;
  final String permalink;
  final String type;
  final bool onSale;
  final bool inStock;
  final double price;
  final double regularPrice;
  final String symbol;
  final double? minPrice;
  final double? maxPrice;
  final List<String> images;
  final List<String> categoryNames;
  final List<int> categoryIds;
  final String shortDescription;
  final String description;
  final double rating;
  final int reviewCount;
  final String sku;
  final List<ProductAttribute> attributes;
  final List<Variation> variations;
  final List<String> fabmSizes;
  final List<FabmColor> fabmColors;

  bool get isVariable => type == 'variable' || variations.isNotEmpty;
  bool get hasPriceRange => minPrice != null && maxPrice != null && (maxPrice! - minPrice!).abs() > 0.001;
  int get discountPercent {
    if (!onSale || regularPrice <= 0 || price >= regularPrice) return 0;
    return ((1 - price / regularPrice) * 100).round();
  }

  factory Product.fromJson(Map<String, dynamic> j) {
    final prices = j['prices'] is Map ? Map<String, dynamic>.from(j['prices'] as Map) : <String, dynamic>{};
    final unit = (prices['currency_minor_unit'] as num?)?.toInt() ?? 2;
    double? minP;
    double? maxP;
    final range = prices['price_range'];
    if (range is Map) {
      minP = minorToDouble(range['min_amount'], unit);
      maxP = minorToDouble(range['max_amount'], unit);
    }

    final images = <String>[];
    if (j['images'] is List) {
      for (final e in j['images'] as List) {
        if (e is Map && '${e['src'] ?? ''}'.isNotEmpty) images.add('${e['src']}');
      }
    }

    final catNames = <String>[];
    final catIds = <int>[];
    if (j['categories'] is List) {
      for (final e in j['categories'] as List) {
        if (e is Map) {
          catNames.add(decodeHtml('${e['name'] ?? ''}'));
          catIds.add((e['id'] as num?)?.toInt() ?? 0);
        }
      }
    }

    final attrs = <ProductAttribute>[];
    if (j['attributes'] is List) {
      for (final e in j['attributes'] as List) {
        if (e is Map) attrs.add(ProductAttribute.fromJson(Map<String, dynamic>.from(e)));
      }
    }

    final vars = <Variation>[];
    if (j['variations'] is List) {
      for (final e in j['variations'] as List) {
        if (e is Map) {
          final map = <String, String>{};
          if (e['attributes'] is List) {
            for (final a in e['attributes'] as List) {
              if (a is Map) map[decodeHtml('${a['name'] ?? ''}').toLowerCase()] = '${a['value'] ?? ''}'.toLowerCase();
            }
          }
          vars.add(Variation(id: (e['id'] as num).toInt(), attrs: map));
        }
      }
    }

    return Product(
      id: (j['id'] as num).toInt(),
      name: decodeHtml('${j['name'] ?? ''}'),
      permalink: '${j['permalink'] ?? AppConfig.baseUrl}',
      type: '${j['type'] ?? 'simple'}',
      onSale: j['on_sale'] == true,
      inStock: j['is_in_stock'] != false,
      price: minorToDouble(prices['price'], unit),
      regularPrice: minorToDouble(prices['regular_price'] ?? prices['price'], unit),
      symbol: decodeHtml('${prices['currency_symbol'] ?? '\u09F3'}'),
      minPrice: minP,
      maxPrice: maxP,
      images: images,
      categoryNames: catNames,
      categoryIds: catIds,
      shortDescription: decodeHtml('${j['short_description'] ?? ''}'),
      description: decodeHtml('${j['description'] ?? ''}'),
      rating: double.tryParse('${j['average_rating'] ?? 0}') ?? 0,
      reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
      sku: '${j['sku'] ?? ''}',
      attributes: attrs,
      variations: vars,
      fabmSizes: (j['fabm_options'] is Map && (j['fabm_options']['sizes'] is List)) ? (j['fabm_options']['sizes'] as List).map((e) => decodeHtml('$e')).toList() : const [],
      fabmColors: (j['fabm_options'] is Map && (j['fabm_options']['colors'] is List)) ? (j['fabm_options']['colors'] as List).whereType<Map>().map((e) => FabmColor(name: decodeHtml('${e['name'] ?? ''}'), hex: '${e['hex'] ?? '#cccccc'}', image: '${e['image'] ?? ''}')).toList() : const [],
    );
  }
}

class CartItem {
  const CartItem({
    required this.key,
    required this.id,
    required this.name,
    required this.quantity,
    required this.image,
    required this.unitPrice,
    required this.regularPrice,
    required this.lineTotal,
    required this.variation,
    this.fabmColor = '',
    this.fabmSize = '',
  });

  final String key;
  final int id;
  final String name;
  final int quantity;
  final String image;
  final double unitPrice;
  final double regularPrice;
  final double lineTotal;
  final List<MapEntry<String, String>> variation;
  final String fabmColor;
  final String fabmSize;

  factory CartItem.fromJson(Map<String, dynamic> j, int unit) {
    final prices = j['prices'] is Map ? Map<String, dynamic>.from(j['prices'] as Map) : <String, dynamic>{};
    final totals = j['totals'] is Map ? Map<String, dynamic>.from(j['totals'] as Map) : <String, dynamic>{};
    final vars = <MapEntry<String, String>>[];
    if (j['variation'] is List) {
      for (final v in j['variation'] as List) {
        if (v is Map) {
          vars.add(MapEntry(decodeHtml('${v['attribute'] ?? ''}'), decodeHtml('${v['value'] ?? ''}')));
        }
      }
    }
    String img = '';
    var fabmColor = '';
    var fabmSize = '';
    if (j['item_data'] is List) {
      for (final d in j['item_data'] as List) {
        if (d is Map) {
          final label = decodeHtml('${d['name'] ?? d['key'] ?? ''}').toLowerCase();
          final value = decodeHtml('${d['value'] ?? ''}');
          if (const ['color', 'colour', 'fabm_color', 'fabm color'].contains(label)) fabmColor = value;
          if (const ['size', 'fabm_size', 'fabm size'].contains(label)) fabmSize = value;
        }
      }
    }
    if (j['images'] is List && (j['images'] as List).isNotEmpty) {
      final first = (j['images'] as List).first;
      if (first is Map) img = '${first['thumbnail'] ?? first['src'] ?? ''}';
    }
    return CartItem(
      key: '${j['key']}',
      id: (j['id'] as num).toInt(),
      name: decodeHtml('${j['name'] ?? ''}'),
      quantity: (j['quantity'] as num?)?.toInt() ?? 1,
      image: img,
      unitPrice: minorToDouble(prices['price'], unit),
      regularPrice: minorToDouble(prices['regular_price'] ?? prices['price'], unit),
      lineTotal: minorToDouble(totals['line_total'], unit),
      variation: vars,
      fabmColor: fabmColor,
      fabmSize: fabmSize,
    );
  }
}

class CartData {
  const CartData({
    required this.items,
    required this.itemsCount,
    required this.symbol,
    required this.subtotal,
    required this.discount,
    required this.shipping,
    required this.total,
    required this.coupons,
    required this.needsShipping,
  });

  final List<CartItem> items;
  final int itemsCount;
  final String symbol;
  final double subtotal;
  final double discount;
  final double shipping;
  final double total;
  final List<String> coupons;
  final bool needsShipping;

  static const CartData empty = CartData(
    items: [],
    itemsCount: 0,
    symbol: '\u09F3',
    subtotal: 0,
    discount: 0,
    shipping: 0,
    total: 0,
    coupons: [],
    needsShipping: false,
  );

  factory CartData.fromJson(Map<String, dynamic> j) {
    final totals = j['totals'] is Map ? Map<String, dynamic>.from(j['totals'] as Map) : <String, dynamic>{};
    final unit = (totals['currency_minor_unit'] as num?)?.toInt() ?? 2;
    final items = <CartItem>[];
    if (j['items'] is List) {
      for (final e in j['items'] as List) {
        if (e is Map) items.add(CartItem.fromJson(Map<String, dynamic>.from(e), unit));
      }
    }
    final coupons = <String>[];
    if (j['coupons'] is List) {
      for (final c in j['coupons'] as List) {
        if (c is Map && c['code'] != null) coupons.add('${c['code']}');
      }
    }
    return CartData(
      items: items,
      itemsCount: (j['items_count'] as num?)?.toInt() ?? items.fold<int>(0, (s, i) => s + i.quantity),
      symbol: decodeHtml('${totals['currency_symbol'] ?? '\u09F3'}'),
      subtotal: minorToDouble(totals['total_items'], unit),
      discount: minorToDouble(totals['total_discount'], unit),
      shipping: minorToDouble(totals['total_shipping'], unit),
      total: minorToDouble(totals['total_price'], unit),
      coupons: coupons,
      needsShipping: j['needs_shipping'] == true,
    );
  }
}

class BannerItem {
  const BannerItem({required this.image, required this.link, required this.title, required this.sub, required this.button});
  final String image;
  final String link;
  final String title;
  final String sub;
  final String button;
}

class ChatProduct {
  const ChatProduct({required this.id, required this.name, required this.price, required this.image});
  final int id;
  final String name;
  final String price;
  final String image;

  factory ChatProduct.fromJson(Map<String, dynamic> j) => ChatProduct(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: decodeHtml('${j['name'] ?? ''}'),
        price: '${j['price'] ?? ''}',
        image: '${j['image'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'price': price, 'image': image};
}

class ChatReply {
  const ChatReply(this.text, this.products, {this.handoff = false});
  final String text;
  final List<ChatProduct> products;

  /// The AI could not answer: the app offers call / WhatsApp.
  final bool handoff;
}

class MenuLink {
  const MenuLink(this.title, this.url);
  final String title;
  final String url;
}

class SiteConfig {
  const SiteConfig({
    required this.banners,
    required this.urls,
    required this.phone,
    required this.whatsapp,
    required this.logo,
    required this.siteName,
    this.freeShipOver = 0,
    this.menu = const <MenuLink>[],
  });

  final List<BannerItem> banners;
  final Map<String, String> urls;
  final String phone;
  final String whatsapp;
  final String logo;
  final String siteName;
  final double freeShipOver;
  final List<MenuLink> menu;

  String url(String key, String fallbackPath) {
    final v = urls[key];
    if (v != null && v.isNotEmpty) return v;
    return '${AppConfig.baseUrl}$fallbackPath';
  }

  static const SiteConfig defaults = SiteConfig(
    banners: [],
    urls: {},
    phone: '01636382064',
    whatsapp: '8801636382064',
    logo: '',
    siteName: 'Fashion Adda BD',
  );

  factory SiteConfig.fromJson(Map<String, dynamic> j) {
    final banners = <BannerItem>[];
    if (j['banners'] is List) {
      for (final e in j['banners'] as List) {
        if (e is Map) {
          final img = '${e['img_m'] ?? ''}'.isNotEmpty ? '${e['img_m']}' : '${e['img'] ?? ''}';
          banners.add(BannerItem(
            image: img,
            link: '${e['url'] ?? ''}',
            title: '${e['title'] ?? ''}',
            sub: '${e['sub'] ?? ''}',
            button: '${e['btn'] ?? ''}',
          ));
        }
      }
    }
    final urls = <String, String>{};
    if (j['urls'] is Map) {
      (j['urls'] as Map).forEach((k, v) => urls['$k'] = '$v');
    }
    final menu = <MenuLink>[];
    if (j['menu'] is List) {
      for (final e in j['menu'] as List) {
        if (e is Map && '${e['title'] ?? ''}'.isNotEmpty && '${e['url'] ?? ''}'.isNotEmpty) menu.add(MenuLink('${e['title']}', '${e['url']}'));
      }
    }
    return SiteConfig(
      menu: menu,
      banners: banners,
      urls: urls,
      phone: '${j['phone'] ?? defaults.phone}',
      whatsapp: '${j['whatsapp'] ?? defaults.whatsapp}',
      logo: '${j['logo'] ?? ''}',
      siteName: '${j['site_name'] ?? defaults.siteName}',
      freeShipOver: (j['free_ship_over'] as num?)?.toDouble() ?? 0,
    );
  }
}
