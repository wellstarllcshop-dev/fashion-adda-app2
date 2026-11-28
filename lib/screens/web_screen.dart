import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../config.dart';
import '../lang.dart';
import '../state/cart_state.dart';
import '../state/site_state.dart';
import '../widgets/common.dart';

/// Hides the website header / footer / mobile bottom bar so website pages feel like app screens.
const String _appChromeJs = r'''
(function(){
  try {
    if (document.getElementById('fa-app-css')) return;
    var s = document.createElement('style');
    s.id = 'fa-app-css';
    s.textContent = 'header.fh,#fh,.fh-topbar,.fab-ft,.fab-bnav,.fab-seller-chat-tab,#wpadminbar{display:none!important}html{margin-top:0!important}body{padding-top:0!important;padding-bottom:0!important}';
    (document.head || document.documentElement).appendChild(s);
  } catch (e) {}
})();
''';

/// Hides the website's floating round chat bubble (the app has its own Messages tab).
const String _hideBubbleJs = r'''
(function(){
  var n = 0;
  function hide(){
    try {
      var els = document.querySelectorAll('body *');
      for (var j = 0; j < els.length; j++) {
        var el = els[j], cs = getComputedStyle(el);
        if (cs.position !== 'fixed') continue;
        var r = el.getBoundingClientRect();
        if (r.width >= 40 && r.width <= 90 && Math.abs(r.width - r.height) < 8 &&
            r.bottom > innerHeight - 240 && r.right > innerWidth - 160 && parseFloat(cs.borderRadius) >= r.width / 2 - 2) {
          el.style.setProperty('display', 'none', 'important');
        }
      }
    } catch (e) {}
    if (++n < 10) setTimeout(hide, 700);
  }
  hide();
})();
''';

/// Messages tab: opens the website's chat and shows ONLY the chat box (full screen), nothing else of the page.
const String _openChatJs = r'''
(function(){
  if (window.__faChat) return; window.__faChat = 1;
  var tries = 0, clicked = false;
  function post(m){ try { if (window.FaApp) FaApp.postMessage(m); } catch (e) {} }
  // keep the website's chat launcher visible on this screen
  try {
    var st0 = document.getElementById('fa-app-css');
    if (st0) st0.textContent = st0.textContent.replace('.fab-seller-chat-tab,', '');
  } catch (e) {}
  function visible(el){
    var r = el.getBoundingClientRect(), cs = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && cs.display !== 'none' && cs.visibility !== 'hidden' && parseFloat(cs.opacity || '1') > 0.05;
  }
  function isBubble(el, cs, r){
    return r.width >= 40 && r.width <= 90 && Math.abs(r.width - r.height) < 8 &&
      r.bottom > innerHeight - 260 && r.right > innerWidth - 170 && parseFloat(cs.borderRadius) >= r.width / 2 - 2;
  }
  function opener(){
    var all = document.querySelectorAll('body *'), i, el, cs, r;
    // 1) the round chat bubble (bottom right)
    for (i = 0; i < all.length; i++) {
      el = all[i]; cs = getComputedStyle(el);
      if (cs.position !== 'fixed') continue;
      r = el.getBoundingClientRect();
      if (isBubble(el, cs, r)) return el;
    }
    // 2) any small fixed launcher whose class / id says chat or message
    for (i = 0; i < all.length; i++) {
      el = all[i]; cs = getComputedStyle(el);
      if (cs.position !== 'fixed' || !visible(el)) continue;
      var k = ((el.className && el.className.toString()) || '') + ' ' + (el.id || '');
      r = el.getBoundingClientRect();
      if (/chat|message|msg/i.test(k) && r.width <= 120 && r.height <= 120) return el;
    }
    // 3) the "Messages" button of the site menu (never follow its link: it goes to the dashboard)
    var links = document.querySelectorAll('a, button');
    for (i = 0; i < links.length; i++) {
      var tx = (links[i].textContent || '').trim().toLowerCase();
      if (tx === 'messages' || tx === 'message' || tx === 'chat') {
        links[i].addEventListener('click', function(e){ e.preventDefault(); }, false);
        return links[i];
      }
    }
    return null;
  }
  // The chat panel = the container of a visible message input (not the site search box)
  function findPanel(){
    var inputs = document.querySelectorAll('textarea, input[type=text], input:not([type])');
    for (var i = 0; i < inputs.length; i++) {
      var inp = inputs[i];
      var ph = ((inp.placeholder || '') + ' ' + (inp.name || '') + ' ' + (inp.id || '') + ' ' + (inp.className || '')).toLowerCase();
      if (inp.type === 'search' || (/search|coupon|email|phone|zip|postcode/.test(ph) && !/message|msg|chat/.test(ph))) continue;
      if (!visible(inp)) continue;
      var el = inp, best = null;
      while (el && el !== document.body) {
        if (getComputedStyle(el).position === 'fixed') best = el;
        el = el.parentElement;
      }
      if (best && best.getBoundingClientRect().height >= 200) return best;
      el = inp;
      while (el && el !== document.body) {
        var k = ((el.className && el.className.toString()) || '') + ' ' + (el.id || '');
        if (/chat|message|inbox|conversation/i.test(k) && el.getBoundingClientRect().height >= 200) return el;
        el = el.parentElement;
      }
    }
    return null;
  }
  function fullscreen(p){
    var st = document.createElement('style');
    st.textContent = 'html,body{overflow:hidden!important;background:#fff!important}';
    document.head.appendChild(st);
    var el = p;
    while (el && el.parentElement) {
      var par = el.parentElement;
      for (var k = 0; k < par.children.length; k++) {
        var s = par.children[k];
        if (s !== el && s.tagName !== 'SCRIPT' && s.tagName !== 'STYLE') s.style.setProperty('display', 'none', 'important');
      }
      if (par === document.body) break;
      el = par;
    }
    p.style.cssText += ';position:fixed!important;top:0!important;left:0!important;right:0!important;bottom:0!important;width:100%!important;height:100%!important;max-width:none!important;max-height:none!important;margin:0!important;border-radius:0!important;transform:none!important;z-index:2147483647!important;opacity:1!important;visibility:visible!important;';
    post('ok');
  }
  function report(){
    var info = [], all = document.querySelectorAll('body *');
    for (var i = 0; i < all.length && info.length < 12; i++) {
      var el = all[i];
      if (getComputedStyle(el).position !== 'fixed') continue;
      var r = el.getBoundingClientRect();
      if (r.width <= 0 || r.height <= 0) continue;
      info.push(el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') + (el.className ? '.' + el.className.toString().trim().split(/\s+/).join('.') : '') + ' ' + Math.round(r.width) + 'x' + Math.round(r.height));
    }
    post('missing:' + info.join(' | '));
  }
  function go(){
    tries++;
    try {
      var panel = findPanel();
      if (panel) { fullscreen(panel); return; }
      if (!clicked) {
        var o = opener();
        if (o) { o.click(); clicked = true; }
      }
    } catch (e) {}
    if (tries < 40) setTimeout(go, 300); else report();
  }
  go();
})();
''';

/// Shows a page of the Fashion Adda website (login, orders, seller dashboard, checkout, chat...).
/// Cookies are kept by Android WebView, so the customer stays signed in.
class WebScreen extends StatefulWidget {
  const WebScreen({super.key, required this.title, required this.url, this.isTab = false, this.autoChat = false});

  final String title;
  final String url;
  final bool isTab;
  final bool autoChat;

  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  late final WebViewController _c;
  int _progress = 0;
  bool _canBack = false;
  bool _failed = false;
  bool _orderCleared = false;
  int _chatRuns = 0;
  bool _chatMissing = false;
  String _chatInfo = '';

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel('FaApp', onMessageReceived: _onJs)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onPageStarted: (url) {
          if (mounted && _failed) setState(() => _failed = false);
          _inject();
        },
        onPageFinished: (url) async {
          _inject();
          if (widget.autoChat) {
            if (_chatRuns < 4) {
              _chatRuns++;
              _c.runJavaScript(_openChatJs).catchError((_) {});
            }
          } else {
            _c.runJavaScript(_hideBubbleJs).catchError((_) {});
          }
          await _refreshBack();
          _afterPage(url);
        },
        onWebResourceError: (err) {
          if ((err.isForMainFrame ?? false) && mounted) setState(() => _failed = true);
        },
        onNavigationRequest: _onNavigate,
      ));
    _setup();
  }

  Future<void> _setup() async {
    final platform = _c.platform;
    if (platform is AndroidWebViewController) {
      await platform.setOnShowFileSelector(_pickFiles);
    }
    try {
      final ua = await _c.getUserAgent();
      await _c.setUserAgent('${ua ?? 'Mozilla/5.0 (Linux; Android)'} ${AppConfig.uaSuffix}');
    } catch (_) {}
    await _c.loadRequest(Uri.parse(widget.url));
  }

  void _inject() {
    _c.runJavaScript(_appChromeJs).catchError((_) {});
  }

  Future<void> _refreshBack() async {
    final can = await _c.canGoBack();
    if (mounted && can != _canBack) setState(() => _canBack = can);
  }

  void _afterPage(String url) {
    if (!_orderCleared && url.contains('order-received')) {
      _orderCleared = true;
      if (mounted) context.read<CartState>().clearAfterOrder();
    }
  }

  void _onJs(JavaScriptMessage m) {
    if (!mounted) return;
    final s = m.message;
    if (s == 'ok') {
      if (_chatMissing) setState(() => _chatMissing = false);
    } else if (s.startsWith('missing:')) {
      setState(() {
        _chatMissing = true;
        _chatInfo = s.substring(8);
      });
    }
  }

  Widget _chatFallback() {
    final site = context.read<SiteState>().config;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chat_bubble_outline, size: 56, color: AppColors.navy),
              const SizedBox(height: 14),
              Text(t('Chat is not available right now'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/${site.whatsapp}'), mode: LaunchMode.externalApplication).catchError((_) => false),
                  icon: const Icon(Icons.chat_outlined),
                  label: Text(t('WhatsApp')),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () => launchUrl(Uri.parse('tel:${site.phone}'), mode: LaunchMode.externalApplication).catchError((_) => false),
                  icon: const Icon(Icons.call_outlined),
                  label: Text('${t('Call Us')}  ${site.phone}'),
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _chatMissing = false;
                    _chatRuns = 0;
                  });
                  _c.loadRequest(Uri.parse(widget.url));
                },
                child: Text(t('Try again')),
              ),
              if (_chatInfo.isNotEmpty) SelectableText(_chatInfo, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  FutureOr<NavigationDecision> _onNavigate(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    // Messages tab: never let the site's "Messages" link throw the customer onto the account dashboard
    if (widget.autoChat && request.isMainFrame) {
      final low = request.url.toLowerCase();
      if (low.contains('my-account') && !RegExp('message|chat|inbox').hasMatch(low)) return NavigationDecision.prevent;
    }
    const inApp = ['http', 'https', 'about', 'data', 'blob', 'file'];
    if (inApp.contains(uri.scheme)) return NavigationDecision.navigate;
    // tel:, mailto:, whatsapp:, intent: ... -> open the matching Android app
    launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    return NavigationDecision.prevent;
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final multiple = params.mode.name == 'openMultiple';
      final onlyImages = params.acceptTypes.isNotEmpty && params.acceptTypes.every((a) => a.startsWith('image'));
      final res = await FilePicker.platform.pickFiles(
        allowMultiple: multiple,
        type: onlyImages ? FileType.image : FileType.any,
      );
      if (res == null) return <String>[];
      return res.paths.whereType<String>().map((p) => Uri.file(p).toString()).toList();
    } catch (_) {
      return <String>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        if (_progress < 100)
          LinearProgressIndicator(value: _progress / 100, minHeight: 2, color: AppColors.navy, backgroundColor: Colors.transparent),
        Expanded(
          child: Stack(
            children: [
              WebViewWidget(controller: _c),
              if (_chatMissing && widget.autoChat) Positioned.fill(child: ColoredBox(color: Colors.white, child: _chatFallback())),
              if (_failed)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.white,
                    child: StateMessage(
                      message: t('Page could not be loaded'),
                      onRetry: () {
                        setState(() => _failed = false);
                        _c.reload();
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final scaffold = Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        leading: (widget.isTab && _canBack)
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => _c.goBack())
            : null,
        title: Text(widget.title),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => _c.reload()),
        ],
      ),
      body: body,
    );

    if (widget.isTab) return scaffold;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _c.canGoBack()) {
          await _c.goBack();
        } else if (mounted) {
          Navigator.of(context).pop();
        }
      },
      child: scaffold,
    );
  }
}
