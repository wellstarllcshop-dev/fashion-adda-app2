import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'lang.dart';
import 'screens/shell.dart';
import 'state/cart_state.dart';
import 'state/site_state.dart';
import 'state/wishlist_state.dart';
import 'store_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  final prefs = await SharedPreferences.getInstance();
  final api = StoreApi(prefs);
  runApp(
    MultiProvider(
      providers: [
        Provider<StoreApi>.value(value: api),
        ChangeNotifierProvider<LangState>(create: (_) => LangState(prefs)),
        ChangeNotifierProvider<CartState>(create: (_) => CartState(api)..refresh()),
        ChangeNotifierProvider<SiteState>(create: (_) => SiteState(api)..load()),
        ChangeNotifierProvider<WishlistState>(create: (_) => WishlistState(prefs)),
        ChangeNotifierProvider<RecentState>(create: (_) => RecentState(prefs)),
      ],
      child: const FashionAddaApp(),
    ),
  );
}

class FashionAddaApp extends StatelessWidget {
  const FashionAddaApp({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<LangState>();
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.navy).copyWith(
      primary: AppColors.navy,
      secondary: AppColors.gold,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'Fashion Adda',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: AppColors.bg,
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.ink,
          contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      home: const HomeShell(),
    );
  }
}
