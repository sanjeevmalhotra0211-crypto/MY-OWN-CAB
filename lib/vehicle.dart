import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'state.dart';

String vehAsset(String vt) => vt == 'bike' ? 'assets/veh/bike.png' : (vt == 'auto' ? 'assets/veh/auto.png' : 'assets/veh/car.png');

/// Professional top-view vehicle marker that rotates with the vehicle heading.
Marker vehMarker(LatLng p, String vt, num heading, {double size = 44, bool sent = false}) {
  return Marker(
    point: p,
    width: size + 36,
    height: size + 40,
    child: Stack(alignment: Alignment.center, children: [
      if (sent)
        Container(
            width: size + 14,
            height: size + 14,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x222F6FED), border: Border.all(color: const Color(0xFF2F6FED), width: 2.5))),
      Transform.rotate(angle: heading.toDouble() * math.pi / 180, child: Image.asset(vehAsset(vt), width: size, height: size)),
      if (sent)
        Positioned(
            bottom: 0,
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(9)),
                child: const Text('Request sent', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)))),
    ]),
  );
}

Marker dotMarker(LatLng p, Color c, {bool square = false}) => Marker(
      point: p,
      width: 30,
      height: 30,
      child: Container(
          decoration: BoxDecoration(
              color: c,
              shape: square ? BoxShape.rectangle : BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)])),
    );

class Radar extends StatefulWidget {
  const Radar({super.key});
  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: _RadarPainter(c.value), size: Size.infinite)));
}

class _RadarPainter extends CustomPainter {
  final double t;
  _RadarPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.48;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      final fill = Paint()..color = Color.fromRGBO(255, 194, 14, (1 - p) * 0.16);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Color.fromRGBO(255, 194, 14, (1 - p) * 0.9);
      canvas.drawCircle(center, p * maxR, fill);
      canvas.drawCircle(center, p * maxR, line);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => true;
}
