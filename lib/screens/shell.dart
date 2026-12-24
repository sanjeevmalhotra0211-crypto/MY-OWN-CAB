import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../push.dart';
import '../state.dart';
import 'passenger_home.dart';
import 'driver_home.dart';
import 'rides.dart';
import 'wallet.dart';
import 'support.dart';
import 'profile.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  Timer? timer;
  int ticks = 0;
  bool lowShownOnOpen = false;
  final app = AppState.I;

  @override
  void initState() {
    super.initState();
    app.addListener(_onState);
    timer = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Push.register();
      _poll(first: true);
    });
  }

  void _onState() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    app.removeListener(_onState);
    timer?.cancel();
    super.dispose();
  }

  Future<void> _poll({bool first = false}) async {
    ticks++;
    await app.refresh();
    if (!mounted || !app.loggedIn) return;
    final role = app.mode == 'driver' ? 'driver' : 'passenger';
    try {
      final saved = Api.I.prefs.getInt('nid');
      final r = await Api.I.get('notifications', {'since': '${saved ?? -1}', 'role': role});
      final last = idOf(r['last_id']);
      if (saved == null || last > saved) await Api.I.prefs.setInt('nid', last);
      for (final n in (r['items'] as List)) {
        if (!mounted) return;
        await _dialog(n['title'] ?? 'Notice', n['body'] ?? '');
      }
    } catch (_) {}
    // Low wallet reminder for drivers: on open, then every 10 minutes
    if (app.mode == 'driver' && app.driverApproved) {
      final th = Api.I.cfgNum('low_balance_threshold', 10);
      if (app.driverWallet < th && (first || ticks % 20 == 0) && mounted) {
        await _dialog('Low wallet balance',
            'Your wallet balance is ₹${app.driverWallet.toStringAsFixed(2)}. Please recharge to keep receiving rides.',
            recharge: true);
      }
    }
  }

  Future<void> _dialog(String title, String body, {bool recharge = false}) {
    return showDialog(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Later')),
                if (recharge)
                  ElevatedButton(
                      onPressed: () {
                        Navigator.pop(c);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                      },
                      child: const Text('Recharge now')),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    final driver = app.mode == 'driver';
    final pages = <Widget>[
      driver ? const DriverHome() : const PassengerHome(),
      const RidesScreen(),
      const WalletScreen(),
      const SupportScreen(),
      const ProfileScreen(),
    ];
    final labels = ['Home', driver ? 'Earnings' : 'Rides', 'Wallet', 'Support', 'Profile'];
    final icons = [Icons.home_outlined, driver ? Icons.bar_chart : Icons.history, Icons.account_balance_wallet_outlined, Icons.headset_mic_outlined, Icons.person_outline];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        backgroundColor: Colors.white,
        indicatorColor: kYellow,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [for (var i = 0; i < 5; i++) NavigationDestination(icon: Icon(icons[i]), label: labels[i])],
      ),
    );
  }
}
