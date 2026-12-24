import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class Place {
  final String title;
  final String subtitle;
  final LatLng pos;
  Place(this.title, this.subtitle, this.pos);
}

String _s(dynamic v) => v == null ? '' : '$v';
const _ua = {'User-Agent': 'MyOwnCab/1.0'};

Place? _toPlace(dynamic f) {
  try {
    final p = f['properties'] as Map<String, dynamic>;
    final c = f['geometry']['coordinates'] as List;
    final name = _s(p['name']), street = _s(p['street']), hn = _s(p['housenumber']);
    String title = name.isNotEmpty ? name : (street.isNotEmpty ? (hn.isNotEmpty ? '$hn $street' : street) : _s(p['city']));
    if (title.isEmpty) title = _s(p['state']);
    final parts = <String>[];
    for (final x in [if (name.isNotEmpty) street, _s(p['district']), _s(p['city']), _s(p['state'])]) {
      if (x.isNotEmpty && x != title && !parts.contains(x)) parts.add(x);
    }
    return Place(title, parts.join(', '), LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
  } catch (_) {
    return null;
  }
}

/// Fast as-you-type place search (Photon, based on OpenStreetMap), biased to the user's area, India only.
Future<List<Place>> searchPlaces(String q, LatLng? bias) async {
  final params = {'q': q, 'limit': '8', 'lang': 'en', 'bbox': '68.1,6.7,97.4,35.7'};
  if (bias != null) {
    params['lat'] = '${bias.latitude}';
    params['lon'] = '${bias.longitude}';
  }
  final r = await http.get(Uri.https('photon.komoot.io', '/api/', params), headers: _ua).timeout(const Duration(seconds: 8));
  if (r.statusCode != 200) return [];
  final fs = (jsonDecode(r.body)['features'] as List);
  final out = <Place>[];
  for (final f in fs) {
    final p = _toPlace(f);
    if (p != null) out.add(p);
  }
  return out;
}

Future<String> reverseGeocode(LatLng p) async {
  try {
    final r = await http
        .get(Uri.https('photon.komoot.io', '/reverse', {'lat': '${p.latitude}', 'lon': '${p.longitude}', 'lang': 'en'}), headers: _ua)
        .timeout(const Duration(seconds: 8));
    final fs = (jsonDecode(r.body)['features'] as List);
    if (fs.isEmpty) return '';
    final pl = _toPlace(fs.first);
    if (pl == null) return '';
    return pl.subtitle.isEmpty ? pl.title : '${pl.title}, ${pl.subtitle.split(',').first}';
  } catch (_) {
    return '';
  }
}

Future<List<LatLng>> osrmRoute(LatLng a, LatLng b) async {
  try {
    final u = Uri.parse('https://router.project-osrm.org/route/v1/driving/${a.longitude},${a.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson');
    final r = await http.get(u, headers: _ua).timeout(const Duration(seconds: 8));
    final cs = (jsonDecode(r.body)['routes'][0]['geometry']['coordinates'] as List);
    return [for (final c in cs) LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())];
  } catch (_) {
    return [a, b];
  }
}
