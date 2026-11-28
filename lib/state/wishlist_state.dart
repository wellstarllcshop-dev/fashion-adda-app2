import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hearted products, saved on the phone.
class WishlistState extends ChangeNotifier {
  WishlistState(this._prefs) {
    for (final s in _prefs.getStringList('wish_ids') ?? <String>[]) {
      final v = int.tryParse(s);
      if (v != null) _ids.add(v);
    }
  }

  final SharedPreferences _prefs;
  final List<int> _ids = [];

  List<int> get ids => List<int>.unmodifiable(_ids);
  int get count => _ids.length;
  bool has(int id) => _ids.contains(id);

  void toggle(int id) {
    if (!_ids.remove(id)) _ids.insert(0, id);
    _prefs.setStringList('wish_ids', _ids.map((e) => '$e').toList());
    notifyListeners();
  }
}

/// Recently opened products (newest first, max 12).
class RecentState extends ChangeNotifier {
  RecentState(this._prefs) {
    for (final s in _prefs.getStringList('recent_ids') ?? <String>[]) {
      final v = int.tryParse(s);
      if (v != null) _ids.add(v);
    }
  }

  final SharedPreferences _prefs;
  final List<int> _ids = [];

  List<int> get ids => List<int>.unmodifiable(_ids);

  void add(int id) {
    _ids.remove(id);
    _ids.insert(0, id);
    if (_ids.length > 12) _ids.removeRange(12, _ids.length);
    _prefs.setStringList('recent_ids', _ids.map((e) => '$e').toList());
    notifyListeners();
  }
}
