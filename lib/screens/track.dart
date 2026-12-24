import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../api.dart';
import '../loc.dart';
import '../sfx.dart';
import '../state.dart';
import '../vehicle.dart';
import 'ride_chat.dart';

class TrackScreen extends StatefulWidget {
  final int rideId;
  const TrackScreen({super.key, required this.rideId});
  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  Map<String, dynamic>? ride;
  Timer? t;
  int stars = 5;
  String? lastStatus;
  final map = MapController();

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
      final r = await Api.I.get('ride/get', {'id': '${widget.rideId}'});
      final nr = r['ride'] as Map<String, dynamic>;
      final st = '${nr['status']}';
      if (lastStatus == 'requested' && st == 'accepted') Sfx.play('ride_accept');
      final changed = lastStatus != st;
      lastStatus = st;
      if (!mounted) return;
      setState(() => ride = nr);
      if (changed && (st == 'accepted' || st == 'started')) _fit(nr);
    } catch (_) {}
  }

  void _fit(Map<String, dynamic> r) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final d = r['driver'] as Map<String, dynamic>?;
        final a = LatLng(numOf(r['pickup_lat']), numOf(r['pickup_lng']));
        final b = (d != null && d['lat'] != null) ? LatLng(numOf(d['lat']), numOf(d['lng'])) : LatLng(numOf(r['drop_lat']), numOf(r['drop_lng']));
        map.fitCamera(CameraFit.bounds(bounds: LatLngBounds(a, b), padding: const EdgeInsets.all(70), maxZoom: 16));
      } catch (_) {}
    });
  }

  Future<void> _cancel() async {
    try {
      await Api.I.post('ride/cancel', {'id': widget.rideId});
      await _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _rate() async {
    try {
      await Api.I.post('ride/rate', {'id': widget.rideId, 'rating': stars});
    } catch (_) {}
    await AppState.I.refresh();
    if (mounted) Navigator.pop(context);
  }

  void _openChat(Map<String, dynamic> d) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => RideChat(rideId: widget.rideId, title: '${d['name'] ?? 'Captain'}', photo: d['photo_url'] as String?, phone: '${d['phone']}')));
  }

  void _details(Map<String, dynamic> r) {
    showModalBottomSheet(
        context: context,
        builder: (c) => Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Trip details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text('From: ${r['pickup_addr']}'),
                Text('To: ${r['drop_addr']}'),
                Text('Distance: ${r['distance_km']} km'),
                const Divider(),
                Text('Fare: ₹${numOf(r['fare']).toStringAsFixed(0)}'),
                if (numOf(r['discount']) > 0) Text('Coupon ${r['coupon']}: -₹${numOf(r['discount']).toStringAsFixed(0)}'),
                Text('You pay: ₹${numOf(r['total']).toStringAsFixed(0)} (${r['pay_method']})', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ));
  }

  Widget _mapArea(Map<String, dynamic> r, String st) {
    final pick = LatLng(numOf(r['pickup_lat']), numOf(r['pickup_lng']));
    final d = r['driver'] as Map<String, dynamic>?;
    final requested = st == 'requested';
    final markers = <Marker>[
      if (requested)
        for (final n in (r['nearby'] as List? ?? []))
          vehMarker(LatLng(numOf(n['lat']), numOf(n['lng'])), '${r['vehicle_type']}', numOf(n['heading']), sent: n['sent'] == true),
      dotMarker(pick, const Color(0xFF1A9D4A)),
      if (!requested) dotMarker(LatLng(numOf(r['drop_lat']), numOf(r['drop_lng'])), kInk, square: true),
      if (d != null && d['lat'] != null) vehMarker(LatLng(numOf(d['lat']), numOf(d['lng'])), '${d['vehicle_type']}', numOf(d['heading']), size: 50),
    ];
    return Stack(children: [
      FlutterMap(
        key: ValueKey(requested),
        mapController: requested ? null : map,
        options: MapOptions(
            initialCenter: pick,
            initialZoom: 15.2,
            interactionOptions: InteractionOptions(flags: requested ? InteractiveFlag.none : InteractiveFlag.all)),
        children: [
          TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'in.myowncab.my_own_cab'),
          MarkerLayer(markers: markers),
        ],
      ),
      if (requested) const Positioned.fill(child: Radar()),
      if (requested)
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(blurRadius: 12, color: Colors.black26)]),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.radar, color: Color(0xFF2F6FED), size: 20),
                const SizedBox(width: 8),
                Text('Request sent to ${r['sent_count'] ?? 0} of ${r['total_count'] ?? 0} nearby', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _sheetBox(List<Widget> children) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24)), boxShadow: [BoxShadow(blurRadius: 16, color: Colors.black26)]),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: SafeArea(top: false, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children))),
      );

  Widget _searchingSheet(Map<String, dynamic> r) {
    final total = idOf(r['total_count']);
    return _sheetBox([
      const Text('Finding your captain', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      const ClipRRect(borderRadius: BorderRadius.all(Radius.circular(4)), child: LinearProgressIndicator(minHeight: 6, color: kYellow, backgroundColor: Color(0xFFEEF0F3))),
      const SizedBox(height: 10),
      Text(total == 0 ? 'No ${r['vehicle_type']} nearby yet. We keep looking for a few minutes.' : 'Waiting for a captain to accept. We ask the nearest ones first.', style: const TextStyle(color: kGrey)),
      const SizedBox(height: 6),
      Text('Fare ₹${numOf(r['total']).toStringAsFixed(0)} · ${r['pay_method']}', style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: OutlinedButton(onPressed: _cancel, style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: const Text('Cancel search'))),
    ]);
  }

  Widget _pinBox(String c) => Container(
      width: 44,
      height: 48,
      margin: const EdgeInsets.only(left: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFC9D0DC), width: 1.5), borderRadius: BorderRadius.circular(8)),
      child: Text(c, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)));

  Widget _acceptedSheet(Map<String, dynamic> r, String st) {
    final d = (r['driver'] as Map<String, dynamic>?) ?? {};
    final eta = r['eta_min'];
    final km = numOf(r['driver_distance_km']);
    final photo = d['photo_url'] as String?;
    final started = st == 'started';
    return _sheetBox([
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: started ? const Color(0xFFEAF1FF) : const Color(0xFFEAF7EE), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          started
              ? Text(eta == null ? 'Ride in progress' : 'Arriving in $eta mins', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))
              : Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Pickup in '),
                  TextSpan(text: eta == null ? 'a few mins' : '$eta mins', style: const TextStyle(color: Color(0xFF14753A))),
                ]), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          if (!started && r['driver_distance_km'] != null) Text(km < 1 ? 'Captain ${(km * 1000).round()} m away' : 'Captain ${km.toStringAsFixed(1)} km away', style: const TextStyle(color: kGrey)),
        ]),
      ),
      if (!started) ...[
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Start your ride with PIN', style: TextStyle(fontWeight: FontWeight.w700)),
          Row(children: [for (final c in '${r['otp']}'.split('')) _pinBox(c)]),
        ]),
      ],
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d['vehicle_no'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text('${d['vehicle_model'] ?? ''}', style: const TextStyle(color: kGrey)),
            const SizedBox(height: 6),
            Text('${d['name'] ?? 'Captain'}${d['rating'] != null ? '  ★ ${d['rating']}' : ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ])),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kYellow, width: 3)),
            child: CircleAvatar(radius: 38, backgroundColor: const Color(0xFFCBD3E1), backgroundImage: photo != null ? NetworkImage(photo) : null, child: photo == null ? const Icon(Icons.person, size: 40, color: Colors.white) : null),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(flex: 3, child: OutlinedButton.icon(onPressed: () => _openChat(d), icon: const Icon(Icons.chat_bubble_outline), label: const Text('Message'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)))),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: OutlinedButton.icon(onPressed: () => dial('${d['phone']}'), icon: const Icon(Icons.call), label: const Text('Call'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Text('To: ${r['drop_addr']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
        TextButton(onPressed: () => _details(r), child: const Text('Trip details')),
        TextButton(onPressed: () => dial('112'), style: TextButton.styleFrom(foregroundColor: Colors.red), child: const Text('SOS')),
      ]),
      if (!started) TextButton(onPressed: _cancel, child: const Text('Cancel ride')),
    ]);
  }

  Widget _doneSheet(Map<String, dynamic> r, String st) {
    if (st == 'cancelled') {
      final noDriver = r['cancel_reason'] == 'no_driver';
      return _sheetBox([
        Text(noDriver ? 'No captain found' : 'Ride cancelled', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(noDriver ? 'All nearby captains are busy right now. Please try again.' : 'This ride was cancelled.', style: const TextStyle(color: kGrey)),
        const SizedBox(height: 12),
        ElevatedButton(style: yellowBtn(), onPressed: () => Navigator.pop(context), child: const Text('Back to home')),
      ]);
    }
    return _sheetBox([
      const Text('You have arrived', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text('Pay ₹${numOf(r['total']).toStringAsFixed(0)} (${r['pay_method']})', style: const TextStyle(fontSize: 16)),
      const SizedBox(height: 10),
      const Text('Rate your captain', style: TextStyle(fontWeight: FontWeight.w700)),
      Row(children: [for (var i = 1; i <= 5; i++) IconButton(onPressed: () => setState(() => stars = i), icon: Icon(i <= stars ? Icons.star : Icons.star_border, color: kYellow, size: 36))]),
      ElevatedButton(style: yellowBtn(), onPressed: _rate, child: const Text('Submit')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final r = ride;
    if (r == null) return Scaffold(appBar: AppBar(title: const Text('Your ride')), body: const Center(child: CircularProgressIndicator(color: kYellow)));
    final st = '${r['status']}';
    Widget sheet;
    if (st == 'requested') {
      sheet = _searchingSheet(r);
    } else if (st == 'accepted' || st == 'started') {
      sheet = _acceptedSheet(r, st);
    } else {
      sheet = _doneSheet(r, st);
    }
    return Scaffold(
      body: Column(children: [
        Expanded(child: Stack(children: [
          Positioned.fill(child: _mapArea(r, st)),
          SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: CircleAvatar(backgroundColor: Colors.white, child: IconButton(icon: const Icon(Icons.arrow_back, color: kInk), onPressed: () => Navigator.pop(context))))),
        ])),
        sheet,
      ]),
    );
  }
}
