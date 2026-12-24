import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../api.dart';
import '../state.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  List<Map<String, dynamic>> txns = [];
  final amount = TextEditingController();
  bool busy = false;
  double balance = 0;
  String get owner => AppState.I.mode == 'driver' ? 'driver' : 'user';

  @override
  void initState() {
    super.initState();
    AppState.I.addListener(() { if (mounted) _load(); });
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('wallet', {'owner': owner});
      if (mounted) setState(() { balance = numOf(r['balance']); txns = (r['txns'] as List).cast<Map<String, dynamic>>(); });
    } catch (_) {}
  }

  Future<void> _recharge() async {
    final a = double.tryParse(amount.text.trim()) ?? 0;
    setState(() => busy = true);
    try {
      final r = await Api.I.post('wallet/recharge', {'amount': a, 'owner': owner});
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PayPage(url: r['pay_url'] as String)));
      try { await Api.I.post('wallet/verify', {'order_id': r['order_id']}); } catch (_) {}
      amount.clear();
      await AppState.I.refresh();
      await _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final min = Api.I.cfgNum(owner == 'driver' ? 'min_recharge_driver' : 'min_recharge_user', owner == 'driver' ? 100 : 10);
    final chips = [min, min * 2, min * 5, min * 10];
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(owner == 'driver' ? 'Driver wallet balance' : 'Wallet balance', style: const TextStyle(color: Color(0xFFC9D3E3))),
              Text('₹${balance.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(height: 16),
          Text('Add money (minimum ₹${min.toStringAsFixed(0)})', style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(prefixText: '₹ ', hintText: 'Amount')),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [for (final c in chips) ActionChip(label: Text('₹${c.toStringAsFixed(0)}'), onPressed: () => setState(() => amount.text = c.toStringAsFixed(0)))]),
          const SizedBox(height: 12),
          ElevatedButton(style: yellowBtn(), onPressed: busy ? null : _recharge, child: Text(busy ? 'Please wait...' : 'Add money')),
          const SizedBox(height: 20),
          const Text('Transactions', style: TextStyle(fontWeight: FontWeight.w800)),
          for (final t in txns)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${t['note']}'),
              subtitle: Text('${t['created']}'),
              trailing: Text('${numOf(t['amount']) >= 0 ? '+' : '-'}₹${numOf(t['amount']).abs().toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w800, color: numOf(t['amount']) >= 0 ? Colors.green[800] : Colors.red)),
            ),
        ]),
      ),
    );
  }
}

class PayPage extends StatefulWidget {
  final String url;
  const PayPage({super.key, required this.url});
  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  late final WebViewController c;
  bool closing = false;
  @override
  void initState() {
    super.initState();
    c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (u) {
        if (u.contains('pay_return.php') && !closing) {
          closing = true;
          Future.delayed(const Duration(seconds: 2), () { if (mounted) Navigator.pop(context); });
        }
      }))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Secure payment')), body: WebViewWidget(controller: c));
}
