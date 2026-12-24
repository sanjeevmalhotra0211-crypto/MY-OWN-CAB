import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiError implements Exception {
  final String message;
  final int code;
  ApiError(this.message, [this.code = 0]);
  @override
  String toString() => message;
}

class Api {
  static final Api I = Api._();
  Api._();
  static const String base = String.fromEnvironment('API_BASE');
  String? token;
  late SharedPreferences prefs;
  Map<String, dynamic> config = {};

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token');
  }

  Future<void> setToken(String? t) async {
    token = t;
    if (t == null) {
      await prefs.remove('token');
    } else {
      await prefs.setString('token', t);
    }
  }

  Uri _uri(String route, [Map<String, String>? q]) =>
      Uri.parse(base).replace(queryParameters: {'r': route, ...?q});

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'X-Token': token!,
      };

  Map<String, dynamic> _parse(http.Response r) {
    Map<String, dynamic> m;
    try {
      m = jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiError('Server error (${r.statusCode})');
    }
    if (m['error'] != null) throw ApiError(m['error'].toString(), r.statusCode);
    return m;
  }

  Future<Map<String, dynamic>> get(String route, [Map<String, String>? q]) async {
    final r = await http.get(_uri(route, q), headers: _headers).timeout(const Duration(seconds: 20));
    return _parse(r);
  }

  Future<Map<String, dynamic>> post(String route, [Map<String, dynamic>? body]) async {
    final r = await http
        .post(_uri(route), headers: _headers, body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 20));
    return _parse(r);
  }

  Future<Map<String, dynamic>> upload(String route, Map<String, String> fields, String fileField, String path) async {
    final req = http.MultipartRequest('POST', _uri(route));
    if (token != null) req.headers['X-Token'] = token!;
    req.fields.addAll(fields);
    req.files.add(await http.MultipartFile.fromPath(fileField, path));
    final r = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 90)));
    return _parse(r);
  }

  Future<void> loadConfig() async {
    try {
      config = await get('config');
    } catch (_) {}
  }

  double cfgNum(String k, double d) => (config[k] is num) ? (config[k] as num).toDouble() : d;
  Map<String, dynamic> get support => (config['support'] as Map<String, dynamic>?) ?? {};
}
