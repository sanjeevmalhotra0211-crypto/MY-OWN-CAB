import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import '../places.dart';
import '../state.dart';

/// Full-screen place search. Results appear while typing (debounced) and update on every keystroke.
class PlaceSearchPage extends StatefulWidget {
  final String title;
  final LatLng? bias;
  final Place? current;
  const PlaceSearchPage({super.key, required this.title, this.bias, this.current});
  @override
  State<PlaceSearchPage> createState() => _PlaceSearchPageState();
}

class _PlaceSearchPageState extends State<PlaceSearchPage> {
  final ctl = TextEditingController();
  List<Place> results = [];
  Timer? deb;
  int seq = 0;
  bool loading = false;
  String note = 'Type a place, hotel, shop or area';

  @override
  void dispose() {
    deb?.cancel();
    super.dispose();
  }

  void _changed(String v) {
    deb?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        results = [];
        loading = false;
        note = 'Type a place, hotel, shop or area';
      });
      return;
    }
    setState(() => loading = true);
    deb = Timer(const Duration(milliseconds: 160), () async {
      final my = ++seq;
      try {
        final r = await searchPlaces(q, widget.bias);
        if (!mounted || my != seq) return;
        setState(() {
          results = r;
          loading = false;
          note = r.isEmpty ? 'No results. Try another spelling.' : '';
        });
      } catch (_) {
        if (mounted && my == seq) {
          setState(() {
            loading = false;
            note = 'Search failed. Check internet.';
          });
        }
      }
    });
  }

  String _dist(Place p) {
    if (widget.bias == null) return '';
    final d = const Distance().as(LengthUnit.Kilometer, widget.bias!, p.pos);
    return '$d km';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: ctl,
            autofocus: true,
            onChanged: _changed,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
                hintText: 'Search',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: ctl.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { ctl.clear(); _changed(''); })),
          ),
        ),
        if (loading) const LinearProgressIndicator(minHeight: 2, color: kYellow, backgroundColor: Colors.transparent),
        Expanded(
          child: ListView(children: [
            if (widget.current != null)
              ListTile(
                  leading: const CircleAvatar(backgroundColor: kYellow, child: Icon(Icons.my_location, color: kInk)),
                  title: const Text('Use current location', style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.pop(context, widget.current)),
            if (note.isNotEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(note, style: const TextStyle(color: kGrey))),
            for (final p in results)
              ListTile(
                leading: const CircleAvatar(backgroundColor: kBg, child: Icon(Icons.place_outlined, color: kInk)),
                title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(p.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(_dist(p), style: const TextStyle(color: kGrey, fontSize: 12)),
                onTap: () => Navigator.pop(context, p),
              ),
          ]),
        ),
      ]),
    );
  }
}
