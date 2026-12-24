import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../sfx.dart';
import '../state.dart';

/// Big full-screen ride request for drivers: bell ring, 15 second countdown, Accept / Decline.
class RidePopup extends StatefulWidget {
  final Map<String, dynamic> ride;
  const RidePopup({super.key, required this.ride});
  @override
  State<RidePopup> createState() => _RidePopupState();
}

class _RidePopupState extends State<RidePopup> {
  static const total = 15;
  int left = total;
  Timer? t;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    Sfx.startBell();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left <= 1) {
        _decline();
      } else if (mounted) {
        setState(() => left--);
      }
    });
  }

  @override
  void dispose() {
    t?.cancel();
    Sfx.stopBell();
    super.dispose();
  }

  Future<void> _accept() async {
    if (busy) return;
    busy = true;
    t?.cancel();
    Sfx.stopBell();
    try {
      await Api.I.post('driver/accept', {'id': widget.ride['id']});
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      if (mounted) {
        toast(context, e.message);
        Navigator.pop(context, false);
      }
    }
  }

  Future<void> _decline() async {
    if (busy) return;
    busy = true;
    t?.cancel();
    Sfx.stopBell();
    try {
      await Api.I.post('driver/decline', {'id': widget.ride['id']});
    } catch (_) {}
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.ride;
    final fare = numOf(r['fare']);
    final pct = Api.I.cfgNum('commission_percent', 3);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E10),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              const Spacer(),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('NEW RIDE · ${'${r['vehicle_type']}'.toUpperCase()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kGrey, letterSpacing: 1)),
                      Text('₹${fare.toStringAsFixed(0)}', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
                      Text('You earn ₹${(fare - fare * pct / 100).toStringAsFixed(0)} after ${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)}% commission', style: const TextStyle(fontSize: 12, color: kGrey)),
                    ]),
                    SizedBox(
                      width: 62,
                      height: 62,
                      child: Stack(alignment: Alignment.center, children: [
                        CircularProgressIndicator(value: left / total, strokeWidth: 6, color: kYellow, backgroundColor: const Color(0xFFE3E7EE)),
                        Text('$left', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, children: [
                    Chip(label: Text('${r['pay_method']}'.toUpperCase())),
                    Chip(label: Text('${r['distance_km']} km trip')),
                    Chip(label: Text('Pickup ${r['pickup_distance_km']} km away')),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [const Icon(Icons.circle, size: 12, color: Color(0xFF1A9D4A)), const SizedBox(width: 10), Expanded(child: Text('${r['pickup_addr']}', maxLines: 2, overflow: TextOverflow.ellipsis))]),
                  const SizedBox(height: 10),
                  Row(children: [const Icon(Icons.square, size: 12, color: kInk), const SizedBox(width: 10), Expanded(child: Text('${r['drop_addr']}', maxLines: 2, overflow: TextOverflow.ellipsis))]),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: _decline, style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)), child: const Text('Decline'))),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: ElevatedButton(style: yellowBtn(), onPressed: _accept, child: const Text('Accept ride'))),
                  ]),
                ]),
              ),
              const Spacer(),
            ]),
          ),
        ),
      ),
    );
  }
}
