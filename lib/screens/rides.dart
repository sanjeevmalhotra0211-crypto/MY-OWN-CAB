import 'package:flutter/material.dart';
import '../api.dart';
import '../state.dart';
import 'track.dart';

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesScreenState();
}

class _RidesScreenState extends State<RidesScreen> {
  List<Map<String, dynamic>> rides = [];
  String loadedMode = '';

  Future<void> _load() async {
    final m = AppState.I.mode;
    try {
      final r = await Api.I.get('ride/history', {'as': m == 'driver' ? 'driver' : 'user'});
      if (mounted) setState(() { rides = (r['rides'] as List).cast<Map<String, dynamic>>(); loadedMode = m; });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    AppState.I.addListener(() { if (mounted && loadedMode != AppState.I.mode) _load(); });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final driver = AppState.I.mode == 'driver';
    final total = rides.where((r) => r['status'] == 'completed').fold<double>(0, (s, r) => s + numOf(r['fare']) - numOf(r['commission']));
    return Scaffold(
      appBar: AppBar(title: Text(driver ? 'Earnings' : 'My rides'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          if (driver) Container(margin: const EdgeInsets.all(14), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(16)), child: Text('Earnings (last ${rides.length} rides): ₹${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          if (rides.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No rides yet'))),
          for (final r in rides)
            ListTile(
              leading: const Icon(Icons.local_taxi, color: kInk),
              title: Text('${r['drop_addr']}', maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${r['created']} · ${r['status']}'),
              trailing: Text('₹${numOf(driver ? r['fare'] : r['total']).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackScreen(rideId: idOf(r['id'])))),
            ),
        ]),
      ),
    );
  }
}
