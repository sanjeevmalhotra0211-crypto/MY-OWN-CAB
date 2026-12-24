import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../api.dart';
import '../loc.dart';
import '../state.dart';
import '../vehicle.dart';
import 'ride_chat.dart';
import 'ride_popup.dart';
import 'wallet.dart';

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});
  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  Timer? t;
  bool online = false;
  bool ticking = false;
  bool popupOpen = false;
  bool centered = false;
  Map<String, dynamic>? active;
  List<Map<String, dynamic>> requests = [];
  final shown = <int>{};
  LatLng? myPos;
  double heading = 0;
  final map = MapController();
  final otp = TextEditingController();
  final vno = TextEditingController();
  final vmodel = TextEditingController();
  final lic = TextEditingController();
  String regType = 'bike';
  String? photoPath;
  bool submitting = false;

  @override
  void initState() {
    super.initState();
    final ov = '${AppState.I.driver?['online']}';
    online = ov == '1' || ov == 'true';
    AppState.I.addListener(_s);
    t = Timer.periodic(const Duration(seconds: 4), (_) => _tick());
  }

  void _s() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppState.I.removeListener(_s);
    t?.cancel();
    super.dispose();
  }

  Future<void> _tick() async {
    if (ticking || !mounted || AppState.I.mode != 'driver' || !AppState.I.driverApproved) return;
    ticking = true;
    try {
      final p = await getPos();
      if (p != null) {
        myPos = LatLng(p.latitude, p.longitude);
        heading = p.heading.isNaN || p.heading < 0 ? 0 : p.heading;
        if (!centered) {
          centered = true;
          try {
            map.move(myPos!, 15);
          } catch (_) {}
        }
        if (online) await Api.I.post('driver/location', {'lat': p.latitude, 'lng': p.longitude, 'heading': heading.round()});
      }
      final r = await Api.I.get('driver/requests');
      if (!mounted) return;
      setState(() {
        active = r['active'] as Map<String, dynamic>?;
        requests = (r['requests'] as List).cast<Map<String, dynamic>>();
      });
      AppState.I.driver!['wallet'] = r['wallet'];
      if (active == null && !popupOpen) {
        for (final q in requests) {
          final id = idOf(q['id']);
          if (shown.contains(id)) continue;
          shown.add(id);
          popupOpen = true;
          final ok = await Navigator.push<bool>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => RidePopup(ride: q)));
          popupOpen = false;
          if (ok == true) {
            ticking = false;
            await AppState.I.refresh();
            await _tick();
          }
          break;
        }
      }
    } catch (_) {
    } finally {
      ticking = false;
    }
  }

  Future<void> _toggle(bool v) async {
    final p = await getPos();
    if (v && p == null) {
      if (mounted) toast(context, 'Turn on location to go online');
      return;
    }
    try {
      await Api.I.post('driver/online', {'online': v ? 1 : 0, 'lat': p?.latitude, 'lng': p?.longitude, 'heading': heading.round()});
      setState(() => online = v);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _call(String route, Map<String, dynamic> body, {String? ok}) async {
    try {
      final r = await Api.I.post(route, body);
      if (ok != null && mounted) toast(context, ok);
      if (route == 'driver/complete' && mounted) {
        final cash = numOf(r['collect_cash']);
        await showDialog(
            context: context,
            builder: (c) => AlertDialog(
                title: const Text('Ride completed'),
                content: Text(cash > 0 ? 'Collect ₹${cash.toStringAsFixed(0)} cash from the passenger.\nCommission deducted: ₹${numOf(r['commission']).toStringAsFixed(2)}' : 'Paid via wallet.\nCommission deducted: ₹${numOf(r['commission']).toStringAsFixed(2)}'),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
      }
      otp.clear();
      await AppState.I.refresh();
      await _tick();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _pickPhoto() async {
    final src = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Take a selfie'), onTap: () => Navigator.pop(c, ImageSource.camera)),
              ListTile(leading: const Icon(Icons.photo_library), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
            ])));
    if (src == null) return;
    try {
      final x = await ImagePicker().pickImage(source: src, imageQuality: 80, maxWidth: 1280, preferredCameraDevice: CameraDevice.front);
      if (x != null && mounted) setState(() => photoPath = x.path);
    } catch (_) {
      if (mounted) toast(context, 'Could not open the camera or gallery');
    }
  }

  Future<void> _register() async {
    if (photoPath == null) {
      toast(context, 'Your photo is required');
      return;
    }
    setState(() => submitting = true);
    try {
      final r = await Api.I.upload('driver/register', {'vehicle_type': regType, 'vehicle_no': vno.text, 'vehicle_model': vmodel.text, 'license_no': lic.text}, 'photo', photoPath!);
      AppState.I.apply(r);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) toast(context, 'Upload failed. Check internet and try again.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = AppState.I.driver;
    if (d == null || d['status'] == 'rejected') return _registerForm(d?['status'] == 'rejected');
    if (d['status'] == 'pending') {
      return Scaffold(
          appBar: AppBar(title: const Text('Driver')),
          body: Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.hourglass_top, size: 56, color: kInk),
            const SizedBox(height: 14),
            const Text('Application under review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Admin will approve your account soon. You will get a notification.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => AppState.I.refresh(), child: const Text('Refresh status')),
          ]))));
    }
    final th = Api.I.cfgNum('low_balance_threshold', 10);
    final wallet = AppState.I.driverWallet;
    final vt = '${d['vehicle_type']}';
    final markers = <Marker>[
      if (myPos != null) vehMarker(myPos!, vt, heading, size: 50),
      if (active != null) dotMarker(LatLng(numOf(active!['pickup_lat']), numOf(active!['pickup_lng'])), const Color(0xFF1A9D4A)),
      if (active != null) dotMarker(LatLng(numOf(active!['drop_lat']), numOf(active!['drop_lng'])), kInk, square: true),
    ];
    return Scaffold(
      body: Stack(children: [
        FlutterMap(
          mapController: map,
          options: MapOptions(initialCenter: const LatLng(28.6139, 77.2090), initialZoom: 14),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'in.myowncab.my_own_cab'),
            MarkerLayer(markers: markers),
          ],
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(blurRadius: 12, color: Colors.black26)]),
              child: Row(children: [
                Icon(Icons.circle, size: 12, color: online ? const Color(0xFF1A9D4A) : Colors.grey),
                const SizedBox(width: 10),
                Expanded(child: Text(online ? 'You’re online' : 'You’re offline', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: wallet < th ? const Color(0xFFFDE8E8) : const Color(0xFFEAF7EE), borderRadius: BorderRadius.circular(12)),
                    child: Text('Wallet ₹${wallet.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: wallet < th ? const Color(0xFF9B1C1C) : const Color(0xFF14753A)))),
                Switch(value: online, activeColor: kYellow, onChanged: _toggle),
              ]),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24)), boxShadow: [BoxShadow(blurRadius: 16, color: Colors.black26)]),
            padding: const EdgeInsets.all(16),
            child: SafeArea(top: false, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (wallet < th)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFDE8E8), borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFF9B1C1C)),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Wallet balance is low. Recharge to keep getting rides.', style: TextStyle(color: Color(0xFF9B1C1C), fontWeight: FontWeight.w700, fontSize: 13))),
                    ElevatedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())), child: const Text('Recharge')),
                  ]),
                ),
              if (active != null)
                _activeCard(active!)
              else
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(online ? 'Waiting for ride requests nearby...' : 'Go online to start receiving rides', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            ]))),
          ),
        ),
      ]),
    );
  }

  Widget _activeCard(Map<String, dynamic> r) {
    final st = '${r['status']}';
    final p = r['passenger'] as Map<String, dynamic>?;
    final name = '${p?['name'] ?? ''}'.isEmpty ? 'Passenger' : '${p?['name']}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(st == 'accepted' ? 'Go to pickup' : 'Ride in progress', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: kInk, child: Icon(Icons.person, color: kYellow)),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('Drop: ${r['drop_addr']}', maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.chat_bubble_outline), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RideChat(rideId: idOf(r['id']), title: name, phone: '${p?['phone']}')))),
          IconButton(icon: const Icon(Icons.call), onPressed: () => dial('${p?['phone']}')),
        ]),
      ),
      Text('₹${numOf(r['total']).toStringAsFixed(0)} · ${r['pay_method']}', style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      if (st == 'accepted') ...[
        OutlinedButton.icon(onPressed: () => navigateTo(numOf(r['pickup_lat']), numOf(r['pickup_lng'])), icon: const Icon(Icons.navigation), label: const Text('Navigate to pickup')),
        const SizedBox(height: 8),
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'Passenger PIN', counterText: '')),
        const SizedBox(height: 8),
        ElevatedButton(style: yellowBtn(), onPressed: () => _call('driver/start', {'id': r['id'], 'otp': otp.text.trim()}, ok: 'Ride started'), child: const Text('Start ride')),
        TextButton(onPressed: () => _call('driver/release', {'id': r['id']}), child: const Text('Cannot take this ride')),
      ] else ...[
        OutlinedButton.icon(onPressed: () => navigateTo(numOf(r['drop_lat']), numOf(r['drop_lng'])), icon: const Icon(Icons.navigation), label: const Text('Navigate to drop')),
        const SizedBox(height: 8),
        ElevatedButton(style: yellowBtn(), onPressed: () => _call('driver/complete', {'id': r['id']}), child: const Text('Complete ride')),
      ],
    ]);
  }

  Widget _registerForm(bool rejected) {
    final fares = ((Api.I.config['fares'] as List?) ?? []).cast<Map<String, dynamic>>();
    if (fares.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: const Text('Become a driver')),
          body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Could not load vehicle types. Check internet.'),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () async { await Api.I.loadConfig(); if (mounted) setState(() {}); }, child: const Text('Retry')),
          ])));
    }
    if (!fares.any((f) => f['vehicle_type'] == regType)) regType = fares[0]['vehicle_type'] as String;
    return Scaffold(
      appBar: AppBar(title: const Text('Become a driver')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (rejected) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Your last application was rejected. You can submit again.', style: TextStyle(color: Colors.red))),
        Center(
          child: GestureDetector(
            onTap: _pickPhoto,
            child: Stack(children: [
              CircleAvatar(radius: 56, backgroundColor: const Color(0xFFCBD3E1), backgroundImage: photoPath != null ? FileImage(File(photoPath!)) : null, child: photoPath == null ? const Icon(Icons.person, size: 56, color: Colors.white) : null),
              const Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 18, backgroundColor: kYellow, child: Icon(Icons.photo_camera, size: 18, color: kInk))),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        const Center(child: Text('Your photo is required (passengers will see it)', style: TextStyle(color: kGrey, fontSize: 12))),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: regType,
          decoration: const InputDecoration(labelText: 'Vehicle type'),
          items: [for (final f in fares) DropdownMenuItem(value: f['vehicle_type'] as String, child: Text(f['label'] as String))],
          onChanged: (v) => setState(() => regType = v ?? regType),
        ),
        const SizedBox(height: 12),
        TextField(controller: vno, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Vehicle number')),
        const SizedBox(height: 12),
        TextField(controller: vmodel, decoration: const InputDecoration(labelText: 'Vehicle model')),
        const SizedBox(height: 12),
        TextField(controller: lic, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Driving licence number')),
        const SizedBox(height: 20),
        ElevatedButton(style: yellowBtn(), onPressed: submitting ? null : _register, child: Text(submitting ? 'Uploading...' : 'Submit for approval')),
      ]),
    );
  }
}
