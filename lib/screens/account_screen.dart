import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../lang.dart';
import '../state/site_state.dart';
import '../widgets/common.dart';
import 'home_screen.dart' show LangToggle;
import 'web_screen.dart';
import 'wishlist_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  void _web(BuildContext context, String title, String url) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WebScreen(title: title, url: url)));
  }

  Future<void> _external(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _tile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: const Color(0xFFEEF2FA), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: AppColors.navy),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink, fontSize: 15)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.oldPrice),
      onTap: onTap,
    );
  }

  Widget _group(String? title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
              child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 0.4)),
            ),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final site = context.watch<SiteState>().config;
    context.watch<LangState>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(t('Account'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [AppColors.navy, AppColors.navyLight], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: site.logo.isNotEmpty
                      ? Padding(padding: const EdgeInsets.all(6), child: NetImage(url: site.logo, fit: BoxFit.contain))
                      : const Center(child: Text('FA', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w900, fontSize: 20))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(site.siteName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(t('Shop Smart, Live Stylish'), style: const TextStyle(color: AppColors.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _group(t('Shopping'), [
            _tile(Icons.favorite_border, t('My Wishlist'), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WishlistScreen()))),
            _tile(Icons.person_outline, t('My Account'), () => _web(context, t('My Account'), site.url('account', '/my-account/'))),
            _tile(Icons.receipt_long_outlined, t('My Orders'), () => _web(context, t('My Orders'), site.url('orders', '/my-account/orders/'))),
            _tile(Icons.local_shipping_outlined, t('Track Order'), () => _web(context, t('Track Order'), site.url('track', '/track-order/'))),
          ]),
          if (site.menu.any((m) => !const ['home', 'shop', 'track order', 'contact', 'become a seller'].contains(m.title.toLowerCase().trim())))
            _group(t('Marketplace'), [
              for (final m in site.menu)
                if (!const ['home', 'shop', 'track order', 'contact', 'become a seller'].contains(m.title.toLowerCase().trim()))
                  _tile(Icons.arrow_outward, m.title, () => _web(context, m.title, m.url)),
            ]),
          _group(t('Seller Zone'), [
            _tile(Icons.storefront_outlined, t('Become a Seller'), () => _web(context, t('Become a Seller'), site.url('seller_apply', '/become-a-seller/'))),
            _tile(Icons.dashboard_outlined, t('Seller Dashboard'), () => _web(context, t('Seller Dashboard'), site.url('seller_dashboard', '/seller-dashboard/'))),
            _tile(Icons.login, t('Seller Login'), () => _web(context, t('Seller Login'), site.url('seller_login', '/my-account/?fabm_seller=1'))),
          ]),
          _group(t('Help & Info'), [
            _tile(Icons.support_agent_outlined, t('Contact Us'), () => _web(context, t('Contact Us'), site.url('contact', '/contact/'))),
            _tile(Icons.call_outlined, '${t('Call Us')}  ${site.phone}', () => _external('tel:${site.phone}')),
            _tile(Icons.chat_outlined, t('WhatsApp'), () => _external('https://wa.me/${site.whatsapp}')),
            if ((site.urls['privacy'] ?? '').isNotEmpty)
              _tile(Icons.privacy_tip_outlined, t('Privacy Policy'), () => _web(context, t('Privacy Policy'), site.urls['privacy']!)),
            if ((site.urls['terms'] ?? '').isNotEmpty)
              _tile(Icons.description_outlined, t('Terms & Conditions'), () => _web(context, t('Terms & Conditions'), site.urls['terms']!)),
          ]),
          _group(null, [
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: const Color(0xFFEEF2FA), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.language, size: 20, color: AppColors.navy),
              ),
              title: Text(t('Language'), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink, fontSize: 15)),
              trailing: const LangToggle(),
            ),
          ]),
          const SizedBox(height: 18),
          Center(child: Text('Fashion Adda  v${AppConfig.appVersion}', style: const TextStyle(color: AppColors.oldPrice, fontSize: 12))),
        ],
      ),
    );
  }
}
