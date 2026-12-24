import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../api.dart';
import '../loc.dart';
import '../places.dart';
import '../sfx.dart';
import '../state.dart';
import '../vehicle.dart';
import 'search_page.dart';
import 'track.dart';

class PassengerHome extends StatefulWidget {
  const PassengerHome({super.key});
  @override
  State<PassengerHome> createState() => _PassengerHomeState();
}

class _PassengerHomeState extends State<PassengerHome> {
  final map = MapController();
  LatLng? me;
  LatLng? pickup;
  String pickupAddr = 'Locating you...';
  LatLng? drop;
  String dropAddr = '';
  List<LatLng> route = [];
  List<Map<String, dynamic>> nearby = [];
  List<Map<String, dynamic>> options = [];
  String? vt;
  double discount = 0;
  String couponMsg = '';
  String pay = 'cash';
  bool busy = false;
  Timer? poll;
  final coupon = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  void _move(LatLng p, double z) {
    try {
      map.move(p, z);
    } catch (_) {}
  }

  Future<void> _init() async {
    final p = await getPos();
    if (p != null) {
      me = LatLng(p.latitude, p.longitude);
      pickup = me;
      if (mounted) setState(() {});
      _move(me!, 15);
      reverseGeocode(me!).then((a) {
        if (mounted) setState(() => pickupAddr = a.isEmpty ? 'Current location' : a);
      });
    } else if (mounted) {
      setState(() => pickupAddr = 'Tap to set pickup');
      toast(context, 'Turn on location, or type your pickup');
    }
    _pollNearby();
    poll = Timer.periodic(const Duration(seconds: 5), (_) => _pollNearby());
    try {
      final r = await Api.I.get('ride/current');
      if (r['ride'] != null && mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => TrackScreen(rideId: idOf(r['ride']['id']))));
      }
    } catch (_) {}
  }

  Future<void> _pollNearby() async {
    final c = pickup;
    if (c == null || !mounted) return;
    try {
      final r = await Api.I.get('drivers/nearby', {'lat': '${c.latitude}', 'lng': '${c.longitude}', 'vt': vt ?? ''});
      if (mounted) setState(() => nearby = (r['drivers'] as List).cast<Map<String, dynamic>>());
    } catch (_) {}
  }

  Future<void> _pickPickup() async {
    final cur = me == null ? null : Place('Current location', '', me!);
    final p = await Navigator.push<Place>(context, MaterialPageRoute(builder: (_) => PlaceSearchPage(title: 'Pickup location', bias: pickup ?? me, current: cur)));
    if (p == null) return;
    setState(() {
      pickup = p.pos;
      pickupAddr = p.title;
    });
    _move(p.pos, 15);
    _pollNearby();
    if (drop != null) _afterRoute();
  }

  Future<void> _pickDrop() async {
    final p = await Navigator.push<Place>(context, MaterialPageRoute(builder: (_) => PlaceSearchPage(title: 'Where to?', bias: pickup ?? me)));
    if (p == null) return;
    setState(() {
      drop = p.pos;
      dropAddr = p.subtitle.isEmpty ? p.title : '${p.title}, ${p.subtitle.split(',').first}';
    });
    _afterRoute();
  }

  Future<void> _afterRoute() async {
    if (pickup == null || drop == null) return;
    final r = await osrmRoute(pickup!, drop!);
    if (mounted) setState(() => route = r);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        map.fitCamera(CameraFit.bounds(bounds: LatLngBounds(pickup!, drop!), padding: const EdgeInsets.fromLTRB(50, 190, 50, 420)));
      } catch (_) {}
    });
    try {
      final e = await Api.I.post('ride/estimate', {'plat': pickup!.latitude, 'plng': pickup!.longitude, 'dlat': drop!.latitude, 'dlng': drop!.longitude});
      if (!mounted) return;
      setState(() {
        options = (e['options'] as List).cast<Map<String, dynamic>>();
        vt ??= options.isNotEmpty ? options[0]['vehicle_type'] as String : null;
        discount = 0;
        couponMsg = '';
      });
      _pollNearby();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Map<String, dynamic>? get opt {
    for (final o in options) {
      if (o['vehicle_type'] == vt) return o;
    }
    return null;
  }

  double get fare => numOf(opt?['fare']);

  Future<void> _applyCoupon() async {
    if (coupon.text.trim().isEmpty) return;
    try {
      final r = await Api.I.get('coupon/check', {'code': coupon.text.trim(), 'fare': '$fare'});
      setState(() {
        discount = r['ok'] == true ? numOf(r['discount']) : 0;
        couponMsg = '${r['message']}';
      });
    } on ApiError catch (e) {
      setState(() => couponMsg = e.message);
    }
  }

  Future<void> _book() async {
    if (pickup == null || drop == null || vt == null) return;
    setState(() => busy = true);
    try {
      final r = await Api.I.post('ride/book', {
        'vehicle_type': vt,
        'plat': pickup!.latitude, 'plng': pickup!.longitude, 'paddr': pickupAddr,
        'dlat': drop!.latitude, 'dlng': drop!.longitude, 'daddr': dropAddr,
        'coupon': discount > 0 ? coupon.text.trim() : '',
        'pay_method': pay,
      });
      Sfx.play('search_start');
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => TrackScreen(rideId: idOf(r['ride']['id']))));
      if (!mounted) return;
      setState(() {
        drop = null;
        route = [];
        options = [];
        discount = 0;
        coupon.clear();
      });
      if (pickup != null) _move(pickup!, 15);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _row(IconData i, Color c, String label, String text, VoidCallback f) => InkWell(
        onTap: f,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(i, color: c, size: 14),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 11, color: kGrey)),
              Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ])),
            const Icon(Icons.edit_outlined, size: 18, color: kGrey),
          ]),
        ),
      );

  Widget _vehicleTile(Map<String, dynamic> o) {
    final on = o['vehicle_type'] == vt;
    final eta = o['eta_min'];
    return GestureDetector(
      onTap: () {
        setState(() {
          vt = o['vehicle_type'] as String;
          discount = 0;
          couponMsg = '';
        });
        _pollNearby();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF8DC) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? kInk : const Color(0xFFE3E7EE), width: on ? 2 : 1)),
        child: Row(children: [
          Image.asset(vehAsset(o['vehicle_type'] as String), width: 44, height: 44),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${o['label']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text(eta == null ? 'No captain nearby right now' : '$eta min away · ${o['seats']} seats', style: const TextStyle(fontSize: 12, color: kGrey)),
          ])),
          Text('₹${numOf(o['fare']).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ]),
      ),
    );
  }

  Widget _sheet() {
    final f = fare;
    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24)), boxShadow: [BoxShadow(blurRadius: 16, color: Colors.black26)]),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFD5DBE6), borderRadius: BorderRadius.circular(3))),
          const SizedBox(height: 10),
          if (options.isEmpty) const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: kYellow)),
          for (final o in options) _vehicleTile(o),
          Row(children: [
            Expanded(child: TextField(controller: coupon, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Coupon code', isDense: true))),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: _applyCoupon, child: const Text('Apply')),
          ]),
          if (couponMsg.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top: 4), child: Text(couponMsg, style: TextStyle(color: discount > 0 ? Colors.green[800] : Colors.red, fontSize: 13)))),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [const ButtonSegment(value: 'cash', label: Text('Cash')), ButtonSegment(value: 'wallet', label: Text('Wallet ₹${AppState.I.userWallet.toStringAsFixed(0)}'))],
            selected: {pay},
            onSelectionChanged: (s) => setState(() => pay = s.first),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
              style: yellowBtn(),
              onPressed: busy || vt == null || options.isEmpty ? null : _book,
              child: Text(busy ? 'Booking...' : 'Book ${opt?['label'] ?? ''} · ₹${(f - discount).clamp(0, 1e9).toStringAsFixed(0)}')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[
      for (final d in nearby) vehMarker(LatLng(numOf(d['lat']), numOf(d['lng'])), '${d['vt']}', numOf(d['heading'])),
      if (pickup != null) dotMarker(pickup!, const Color(0xFF1A9D4A)),
      if (drop != null) dotMarker(drop!, kInk, square: true),
    ];
    return Scaffold(
      body: Stack(children: [
        FlutterMap(
          mapController: map,
          options: MapOptions(initialCenter: me ?? const LatLng(28.6139, 77.2090), initialZoom: 14),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'in.myowncab.my_own_cab'),
            if (route.length > 1) PolylineLayer(polylines: [Polyline(points: route, strokeWidth: 5, color: const Color(0xFF2F6FED))]),
            MarkerLayer(markers: markers),
          ],
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(blurRadius: 14, color: Colors.black26)]),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _row(Icons.circle, const Color(0xFF1A9D4A), 'PICKUP', pickupAddr, _pickPickup),
                const Divider(height: 1),
                _row(Icons.square, kInk, 'DROP', dropAddr.isEmpty ? 'Where to? Search any place' : dropAddr, _pickDrop),
              ]),
            ),
          ),
        ),
        if (drop == null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 18,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Align(
                  alignment: Alignment.centerRight,
                  child: FloatingActionButton.small(
                      backgroundColor: Colors.white,
                      onPressed: () { if (me != null) { setState(() => pickup = me); _move(me!, 15); _pollNearby(); } },
                      child: const Icon(Icons.my_location, color: kInk))),
              const SizedBox(height: 10),
              ElevatedButton.icon(style: yellowBtn(), onPressed: _pickDrop, icon: const Icon(Icons.search), label: const Text('Where to?')),
              const SizedBox(height: 6),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(14)),
                  child: Text('${nearby.length} captain${nearby.length == 1 ? '' : 's'} nearby', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
            ]),
          )
        else
          Positioned(left: 0, right: 0, bottom: 0, child: _sheet()),
      ]),
    );
  }
}
