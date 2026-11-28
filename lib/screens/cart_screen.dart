import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../state/cart_state.dart';
import '../state/site_state.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'web_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, required this.onShop});
  final VoidCallback onShop;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final TextEditingController _coupon = TextEditingController();

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> action) async {
    final err = await action;
    if (!mounted) return;
    if (err != null) toast(context, err);
  }

  Future<void> _applyCoupon() async {
    final code = _coupon.text.trim();
    if (code.isEmpty) return;
    final cart = context.read<CartState>();
    final err = await cart.applyCoupon(code);
    if (!mounted) return;
    if (err == null) _coupon.clear();
    if (err != null) toast(context, err);
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    final style = TextStyle(
      fontSize: bold ? 17 : 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      color: color ?? (bold ? AppColors.price : AppColors.ink),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [Text(label, style: style.copyWith(color: bold ? AppColors.ink : AppColors.muted)), const Spacer(), Text(value, style: style)]),
    );
  }

  Widget _freeShip(CartData cart, double free) {
    final remaining = free - cart.subtotal;
    final reached = remaining <= 0;
    final progress = (cart.subtotal / free).clamp(0.0, 1.0).toDouble();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFEEF2FA), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(reached ? Icons.check_circle : Icons.local_shipping_outlined, size: 20, color: reached ? const Color(0xFF15803D) : AppColors.navy),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                reached ? t('You get free delivery') : t('Add {x} more for free delivery').replaceFirst('{x}', money(remaining, cart.symbol)),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.ink),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progress, minHeight: 6, color: reached ? const Color(0xFF15803D) : AppColors.navy, backgroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _item(CartItem item, String symbol) {
    final cart = context.read<CartState>();
    final varText = item.variation.map((e) => '${e.key}: ${e.value}').join(' • ');
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 78, height: 78, child: NetImage(url: item.image, cacheWidth: 260))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.25, color: AppColors.ink)),
                if (varText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(varText, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
                if (item.fabmColor.isNotEmpty || item.fabmSize.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text([if (item.fabmColor.isNotEmpty) '${t('Color')}: ${item.fabmColor}', if (item.fabmSize.isNotEmpty) '${t('Size')}: ${item.fabmSize}'].join(' • '), style: const TextStyle(fontSize: 12, color: AppColors.muted))),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(onTap: () => _run(cart.setQuantity(item.key, item.quantity - 1)), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.remove, size: 16))),
                          SizedBox(width: 26, child: Text('${item.quantity}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
                          InkWell(onTap: () => _run(cart.setQuantity(item.key, item.quantity + 1)), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.add, size: 16))),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(money(item.lineTotal, symbol), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.price)),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, color: AppColors.sale),
            onPressed: () => _run(cart.remove(item.key)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CartState>();
    final cart = state.cart;
    context.watch<LangState>();
    final free = context.watch<SiteState>().config.freeShipOver;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(cart.itemsCount > 0 ? '${t('Cart')} (${cart.itemsCount})' : t('Cart'))),
      body: cart.items.isEmpty
          ? StateMessage(
              message: t('Your cart is empty'),
              icon: Icons.shopping_bag_outlined,
              actionLabel: t('Start Shopping'),
              onRetry: widget.onShop,
            )
          : Column(
              children: [
                if (state.busy) const LinearProgressIndicator(minHeight: 2, color: AppColors.navy, backgroundColor: Colors.transparent),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.navy,
                    onRefresh: () => _run(state.refresh()),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        if (free > 0) _freeShip(cart, free),
                        for (final item in cart.items) _item(item, cart.symbol),
                        Container(
                          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _coupon,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _applyCoupon(),
                                      decoration: InputDecoration(
                                        hintText: t('Coupon code'),
                                        isDense: true,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.navy,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      minimumSize: const Size(72, 44),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: _applyCoupon,
                                    child: Text(t('Apply')),
                                  ),
                                ],
                              ),
                              if (cart.coupons.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Wrap(
                                    spacing: 8,
                                    children: [
                                      for (final code in cart.coupons)
                                        InputChip(
                                          label: Text(code),
                                          onDeleted: () => _run(state.removeCoupon(code)),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                          child: Column(
                            children: [
                              _row(t('Subtotal'), money(cart.subtotal, cart.symbol)),
                              if (cart.discount > 0) _row(t('Discount'), '-${money(cart.discount, cart.symbol)}', color: const Color(0xFF15803D)),
                              _row(t('Shipping'), cart.shipping > 0 ? money(cart.shipping, cart.symbol) : t('Calculated at checkout')),
                              const Divider(height: 18),
                              _row(t('Total'), money(cart.total, cart.symbol), bold: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        onPressed: state.busy
                            ? null
                            : () {
                                final url = state.checkoutUrl();
                                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WebScreen(title: t('Checkout'), url: url)));
                              },
                        child: Text(t('Proceed to Checkout')),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
