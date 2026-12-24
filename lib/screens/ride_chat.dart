import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../loc.dart';
import '../state.dart';

class RideChat extends StatefulWidget {
  final int rideId;
  final String title;
  final String? photo;
  final String? phone;
  const RideChat({super.key, required this.rideId, required this.title, this.photo, this.phone});
  @override
  State<RideChat> createState() => _RideChatState();
}

class _RideChatState extends State<RideChat> {
  final msgs = <Map<String, dynamic>>[];
  final input = TextEditingController();
  final scroll = ScrollController();
  Timer? t;
  int last = 0;
  int myId = 0;
  bool showTray = false;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    _load();
    t = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('ride/chat/list', {'id': '${widget.rideId}', 'since': '$last'});
      myId = idOf(r['me']);
      final l = (r['messages'] as List).cast<Map<String, dynamic>>();
      if (l.isNotEmpty && mounted) {
        setState(() {
          msgs.addAll(l);
          last = idOf(l.last['id']);
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (_) {}
  }

  Future<void> _send(Map<String, dynamic> body) async {
    try {
      await Api.I.post('ride/chat/send', {'id': widget.rideId, ...body});
      await _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _sendText() async {
    final b = input.text.trim();
    if (b.isEmpty) return;
    input.clear();
    await _send({'type': 'text', 'body': b});
  }

  Future<void> _sendLocation() async {
    setState(() => showTray = false);
    final p = await getPos();
    if (p == null) {
      if (mounted) toast(context, 'Could not get your location');
      return;
    }
    await _send({'type': 'location', 'lat': p.latitude, 'lng': p.longitude});
  }

  Future<void> _sendImage(ImageSource src) async {
    setState(() => showTray = false);
    try {
      final x = await ImagePicker().pickImage(source: src, imageQuality: 80, maxWidth: 1280);
      if (x == null) return;
      setState(() => sending = true);
      final r = await Api.I.upload('ride/chat/upload', {'id': '${widget.rideId}'}, 'photo', x.path);
      await _send({'type': 'image', 'path': r['path']});
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) toast(context, 'Could not send the photo');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = idOf(m['sender_id']) == myId;
    final type = '${m['type']}';
    Widget content;
    if (type == 'image') {
      content = GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(), body: Center(child: InteractiveViewer(child: Image.network('${m['url']}')))))),
        child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network('${m['url']}', width: 200, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox(width: 200, height: 80, child: Center(child: Text('Photo unavailable'))))),
      );
    } else if (type == 'location') {
      content = InkWell(
        onTap: () => navigateTo(numOf(m['lat']), numOf(m['lng'])),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.location_on, color: mine ? kYellow : Colors.red),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Shared location', style: TextStyle(fontWeight: FontWeight.w700, color: mine ? Colors.white : kInk)),
            Text('Tap to open in Maps', style: TextStyle(fontSize: 12, color: mine ? Colors.white70 : kGrey)),
          ]),
        ]),
      );
    } else {
      content = Text('${m['body']}', style: TextStyle(color: mine ? Colors.white : kInk, fontSize: 15));
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: type == 'image' ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        decoration: BoxDecoration(color: mine ? kInk : const Color(0xFFF1F2F5), borderRadius: BorderRadius.circular(16)),
        child: content,
      ),
    );
  }

  Widget _trayBtn(IconData i, String l, VoidCallback f) => Expanded(
        child: InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              CircleAvatar(radius: 26, backgroundColor: kBg, child: Icon(i, color: kInk)),
              const SizedBox(height: 4),
              Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          CircleAvatar(radius: 18, backgroundColor: kYellow, backgroundImage: widget.photo != null ? NetworkImage(widget.photo!) : null, child: widget.photo == null ? const Icon(Icons.person, color: kInk) : null),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.title, overflow: TextOverflow.ellipsis)),
        ]),
        actions: [if (widget.phone != null) IconButton(icon: const Icon(Icons.call), onPressed: () => dial(widget.phone!))],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.all(14), children: [
            if (msgs.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Say hello. You can also share your location or a photo.', textAlign: TextAlign.center, style: TextStyle(color: kGrey)))),
            for (final m in msgs) _bubble(m),
          ]),
        ),
        if (sending) const LinearProgressIndicator(minHeight: 2, color: kYellow),
        if (showTray)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              _trayBtn(Icons.location_on_outlined, 'Location', _sendLocation),
              _trayBtn(Icons.photo_library_outlined, 'Photo / Screenshot', () => _sendImage(ImageSource.gallery)),
              _trayBtn(Icons.photo_camera_outlined, 'Camera', () => _sendImage(ImageSource.camera)),
            ]),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              IconButton(onPressed: () => setState(() => showTray = !showTray), icon: Icon(showTray ? Icons.close : Icons.add_circle_outline, color: kInk, size: 30)),
              Expanded(child: TextField(controller: input, onSubmitted: (_) => _sendText(), decoration: const InputDecoration(hintText: 'Type a message', isDense: true))),
              const SizedBox(width: 8),
              IconButton.filled(style: IconButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk), onPressed: _sendText, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
