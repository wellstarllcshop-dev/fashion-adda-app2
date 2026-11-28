import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../state/cart_state.dart';
import 'account_screen.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'shop_screen.dart';
import 'chat_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final Set<int> _visited = {0};

  void _go(int i) {
    if (i == 3) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ChatScreen()));
      return;
    }
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CartState>().count;
    context.watch<LangState>();

    final pages = <Widget>[
      const HomeScreen(),
      const ShopScreen(isTab: true),
      CartScreen(onShop: () => _go(1)),
      const SizedBox.shrink(), // Messages opens the chat screen on top
      const AccountScreen(),
    ];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _go,
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFE3EAF7),
          height: 64,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home, color: AppColors.navy), label: t('Home')),
            NavigationDestination(icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view_rounded, color: AppColors.navy), label: t('Shop')),
            NavigationDestination(
              icon: Badge(label: Text('$cartCount'), isLabelVisible: cartCount > 0, child: const Icon(Icons.shopping_cart_outlined)),
              selectedIcon: Badge(label: Text('$cartCount'), isLabelVisible: cartCount > 0, child: const Icon(Icons.shopping_cart, color: AppColors.navy)),
              label: t('Cart'),
            ),
            NavigationDestination(icon: const Icon(Icons.chat_bubble_outline), selectedIcon: const Icon(Icons.chat_bubble, color: AppColors.navy), label: t('Messages')),
            NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person, color: AppColors.navy), label: t('Account')),
          ],
        ),
      ),
    );
  }
}
