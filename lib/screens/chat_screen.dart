import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../state/site_state.dart';
import '../store_api.dart';
import '../widgets/common.dart';
import 'product_screen.dart';

class _Msg {
  _Msg(this.role, this.text, {this.products = const <ChatProduct>[], this.local = false, this.handoff = false});

  final String role; // 'user' | 'assistant'
  final String text;
  final List<ChatProduct> products;
  final bool local; // errors / notices: shown but never sent to the AI
  final bool handoff; // AI could not answer: show call / WhatsApp

  Map<String, dynamic> toJson() => {'r': role, 't': text, 'l': local, 'h': handoff, 'p': products.map((e) => e.toJson()).toList()};

  static _Msg fromJson(Map<String, dynamic> j) {
    final prods = <ChatProduct>[];
    if (j['p'] is List) {
      for (final e in j['p'] as List) {
        if (e is Map) prods.add(ChatProduct.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return _Msg('${j['r']}', '${j['t']}', local: j['l'] == true, handoff: j['h'] == true, products: prods);
  }
}

/// Messages tab: customers ask anything, the store's AI assistant answers.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _sending = false;
  bool _off = false;

  @override
  void initState() {
    super.initState();
    final raw = context.read<StoreApi>().chatHistory();
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          if (e is Map) _msgs.add(_Msg.fromJson(Map<String, dynamic>.from(e)));
        }
      } catch (_) {}
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom(jump: true));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom({bool jump = false}) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent + 200;
    if (jump) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    } else {
      _scroll.animateTo(end, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void _save(StoreApi api) {
    final keep = _msgs.length > 40 ? _msgs.sublist(_msgs.length - 40) : _msgs;
    api.saveChatHistory(jsonEncode(keep.map((m) => m.toJson()).toList()));
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    final api = context.read<StoreApi>();
    setState(() {
      _msgs.add(_Msg('user', text));
      _sending = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());

    final all = _msgs.where((m) => !m.local).map((m) => {'role': m.role, 'content': m.text}).toList();
    final payload = all.length > 14 ? all.sublist(all.length - 14) : all;
    try {
      final r = await api.chat(payload);
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg('assistant', r.text, products: r.products, handoff: r.handoff));
        _sending = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _off = e.status == 503;
        _msgs.add(_Msg('assistant', e.status == 503 ? t('Chat is not available right now') : e.message, local: true));
        _sending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg('assistant', t('Chat is not available right now'), local: true));
        _sending = false;
      });
    }
    _save(api);
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  void _reset() {
    final api = context.read<StoreApi>();
    setState(() {
      _msgs.clear();
      _off = false;
    });
    _save(api);
  }

  void _open(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  Future<void> _openProduct(ChatProduct p) async {
    final api = context.read<StoreApi>();
    final navigator = Navigator.of(context);
    try {
      final full = await api.product(p.id, options: false);
      navigator.push(MaterialPageRoute<void>(builder: (_) => ProductScreen(product: full)));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Widget _bubble(String text, {required bool mine, bool notice = false}) {
    final maxW = MediaQuery.of(context).size.width * 0.8;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: maxW),
        decoration: BoxDecoration(
          color: mine ? AppColors.navy : (notice ? const Color(0xFFFFF4E5) : Colors.white),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
          border: mine ? null : Border.all(color: AppColors.border),
        ),
        child: SelectableText(text, style: TextStyle(fontSize: 14.5, height: 1.35, color: mine ? Colors.white : AppColors.ink)),
      ),
    );
  }

  Widget _productTile(ChatProduct p) {
    return GestureDetector(
      onTap: () => _openProduct(p),
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 68, height: 68, child: NetImage(url: p.image.isEmpty ? null : p.image, cacheWidth: 200)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: 4),
                  Text(p.price, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _handoffButtons() {
    final site = context.read<SiteState>().config;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: OutlinedButton.icon(onPressed: () => _open('https://wa.me/${site.whatsapp}'), icon: const Icon(Icons.chat_outlined, size: 18), label: Text(t('WhatsApp')))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: () => _open('tel:${site.phone}'), icon: const Icon(Icons.call_outlined, size: 18), label: Text(t('Call Us')))),
        ],
      ),
    );
  }

  Widget _message(_Msg m) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bubble(m.text, mine: m.role == 'user', notice: m.local),
        if (m.handoff) _handoffButtons(),
        if (m.products.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: m.products.length,
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemBuilder: (c, i) => _productTile(m.products[i]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _typing() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
        child: const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.navy)),
      ),
    );
  }

  Widget _composer() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: t('Type your question...'),
                  filled: true,
                  fillColor: AppColors.bg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
              onPressed: _sending ? null : () => _send(),
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangState>();
    final site = context.watch<SiteState>().config;
    final suggestions = [t('Track my order'), t('Show new arrivals'), t('Delivery & payment'), t('How to become a seller')];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(t('Chat with us')),
        actions: [
          IconButton(tooltip: t('WhatsApp'), icon: const Icon(Icons.chat_outlined), onPressed: () => _open('https://wa.me/${site.whatsapp}')),
          if (_msgs.isNotEmpty) IconButton(tooltip: t('New chat'), icon: const Icon(Icons.refresh), onPressed: _reset),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              children: [
                if (_msgs.isEmpty) ...[
                  _bubble(t('Hi! I am your Fashion Adda assistant. Ask me about products, prices, delivery or your order.'), mine: false),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final s in suggestions) ActionChip(label: Text(s), backgroundColor: Colors.white, onPressed: () => _send(s))],
                  ),
                ],
                for (final m in _msgs) _message(m),
                if (_sending) _typing(),
              ],
            ),
          ),
          if (_off)
            Container(
              color: const Color(0xFFFFF4E5),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(onPressed: () => _open('https://wa.me/${site.whatsapp}'), icon: const Icon(Icons.chat_outlined), label: Text(t('WhatsApp'))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(onPressed: () => _open('tel:${site.phone}'), icon: const Icon(Icons.call_outlined), label: Text(t('Call Us'))),
                  ),
                ],
              ),
            ),
          _composer(),
        ],
      ),
    );
  }
}
