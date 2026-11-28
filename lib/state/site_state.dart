import 'package:flutter/foundation.dart';

import '../models.dart';
import '../store_api.dart';

class SiteState extends ChangeNotifier {
  SiteState(this.api) {
    final saved = api.peekSiteConfig();
    if (saved != null) config = saved;
  }

  final StoreApi api;
  SiteConfig config = SiteConfig.defaults;
  bool loaded = false;

  Future<void> load() async {
    try {
      config = await api.siteConfig();
    } catch (_) {
      // Bridge plugin not installed yet: the app still works with default links.
    }
    loaded = true;
    notifyListeners();
  }
}
