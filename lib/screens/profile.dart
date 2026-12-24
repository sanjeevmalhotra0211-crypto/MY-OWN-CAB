import 'package:flutter/material.dart';
import '../api.dart';
import '../state.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final name = TextEditingController();
  List<Map<String, dynamic>> coupons = [];

  @override
  void initState() {
    super.initState();
    name.text = '${AppState.I.user?['name'] ?? ''}';
    AppState.I.addListener(() { if (mounted) setState(() {}); });
    Api.I.get('coupon/mine').then((r) { if (mounted) setState(() => coupons = (r['coupons'] as List).cast<Map<String, dynamic>>()); }).catchError((_) {});
  }

  Future<void> _save() async {
    try {
      AppState.I.apply(await Api.I.post('profile/update', {'name': name.text}));
      if (mounted) toast(context, 'Saved');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.I;
    final driver = app.mode == 'driver';
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(leading: const CircleAvatar(radius: 28, backgroundColor: kInk, child: Icon(Icons.person, color: kYellow)), title: Text('${app.user?['phone']}', style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(driver ? 'Driver mode' : 'Passenger mode')),
        TextField(controller: name, decoration: InputDecoration(labelText: 'Your name', suffixIcon: IconButton(icon: const Icon(Icons.check), onPressed: _save))),
        const SizedBox(height: 16),
        Card(
          color: kYellow,
          child: ListTile(
            leading: const Icon(Icons.swap_horiz, color: kInk),
            title: Text(driver ? 'Switch to Passenger' : 'Switch to Driver', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(driver ? 'Book rides as a passenger' : (app.driver == null ? 'Register your vehicle to earn' : 'Go online and take rides')),
            onTap: () => app.setMode(driver ? 'passenger' : 'driver'),
          ),
        ),
        if (!driver) ...[
          const SizedBox(height: 12),
          const Text('My coupons', style: TextStyle(fontWeight: FontWeight.w800)),
          if (coupons.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('No active coupons', style: TextStyle(color: kGrey))),
          for (final c in coupons) Card(child: ListTile(leading: const Icon(Icons.local_offer, color: kInk), title: Text('${c['code']}', style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('${c['text']}'))),
        ],
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => app.logout(), child: const Text('Log out')),
      ]),
    );
  }
}
