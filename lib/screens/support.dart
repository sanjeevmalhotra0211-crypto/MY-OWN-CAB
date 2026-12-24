import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../loc.dart';
import '../state.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  @override
  void initState() {
    super.initState();
    Api.I.loadConfig().then((_) { if (mounted) setState(() {}); });
  }

  Future<void> _complaint() async {
    final s = TextEditingController();
    final b = TextEditingController();
    await showDialog(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Report an issue'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: s, decoration: const InputDecoration(labelText: 'Subject')),
                const SizedBox(height: 8),
                TextField(controller: b, maxLines: 4, decoration: const InputDecoration(labelText: 'Details')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                ElevatedButton(
                    onPressed: () async {
                      try {
                        await Api.I.post('complaint/create', {'subject': s.text, 'body': b.text});
                        if (c.mounted) Navigator.pop(c);
                        if (mounted) toast(context, 'Complaint submitted');
                      } on ApiError catch (e) {
                        if (c.mounted) toast(c, e.message);
                      }
                    },
                    child: const Text('Submit')),
              ],
            ));
  }

  Widget _tile(IconData i, String t, String sub, VoidCallback f) => Card(child: ListTile(leading: CircleAvatar(backgroundColor: kYellow, child: Icon(i, color: kInk)), title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(sub), onTap: f));

  @override
  Widget build(BuildContext context) {
    final s = Api.I.support;
    final driver = AppState.I.mode == 'driver';
    final chat = driver ? s['chat_drivers'] == true : s['chat_users'] == true;
    final phone = '${s['phone'] ?? ''}', email = '${s['email'] ?? ''}', wa = '${s['whatsapp'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (chat) _tile(Icons.chat, 'Live chat with agent', 'Fast replies from our team', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatScreen()))),
        if (s['call_enabled'] == true && phone.isNotEmpty) _tile(Icons.call, 'Call us', phone, () => dial(phone)),
        if (email.isNotEmpty) _tile(Icons.email_outlined, 'Email us', email, () => openUri(Uri(scheme: 'mailto', path: email))),
        if (wa.isNotEmpty) _tile(Icons.message_outlined, 'WhatsApp', wa, () => openUri(Uri.parse('https://wa.me/${wa.replaceAll(RegExp(r'\D'), '')}'))),
        _tile(Icons.report_gmailerrorred, 'Report an issue', 'Ride, payment or behaviour complaint', _complaint),
        if ('${s['hours'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('Support hours: ${s['hours']}', textAlign: TextAlign.center, style: const TextStyle(color: kGrey))),
      ]),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final msgs = <Map<String, dynamic>>[];
  final input = TextEditingController();
  final scroll = ScrollController();
  Timer? t;
  int last = 0;

  @override
  void initState() {
    super.initState();
    _load();
    t = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('chat/messages', {'since': '$last'});
      final l = (r['messages'] as List).cast<Map<String, dynamic>>();
      if (l.isNotEmpty && mounted) {
        setState(() { msgs.addAll(l); last = idOf(l.last['id']); });
        WidgetsBinding.instance.addPostFrameCallback((_) { if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent); });
      }
    } catch (_) {}
  }

  Future<void> _send() async {
    final b = input.text.trim();
    if (b.isEmpty) return;
    input.clear();
    try {
      await Api.I.post('chat/send', {'body': b, 'role': AppState.I.mode == 'driver' ? 'driver' : 'passenger'});
      await _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live chat')),
      body: Column(children: [
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.all(14), children: [
            if (msgs.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Say hello. An agent will reply shortly.', style: TextStyle(color: kGrey)))),
            for (final m in msgs)
              Align(
                alignment: m['sender'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
                  decoration: BoxDecoration(color: m['sender'] == 'user' ? kInk : Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Text('${m['body']}', style: TextStyle(color: m['sender'] == 'user' ? Colors.white : kInk)),
                ),
              ),
          ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(child: TextField(controller: input, onSubmitted: (_) => _send(), decoration: const InputDecoration(hintText: 'Type a message', isDense: true))),
              const SizedBox(width: 8),
              IconButton.filled(style: IconButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk), onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
