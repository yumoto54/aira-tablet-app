import 'package:flutter/material.dart';

import 'runtime/api_session.dart';

/// 初回(未登録)のとき、起動コードを入力してもらう画面。スタッフ向けなので、日本語と英語を並べて出す。
/// 起動コードは、管理画面の「端末(タブレット)」で発行する。
class ActivationPage extends StatefulWidget {
  const ActivationPage({super.key, required this.onActivated});

  final VoidCallback onActivated;

  @override
  State<ActivationPage> createState() => _ActivationPageState();
}

class _ActivationPageState extends State<ActivationPage> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _messageFor(ActivationOutcome o) {
    switch (o) {
      case ActivationOutcome.invalidCode:
        return '起動コードが正しくないか、期限切れ・使用済みです。\nThe code is invalid, expired or already used.';
      case ActivationOutcome.inactive:
        return 'このクライアントは、現在ご利用いただけません。\nThis account is not active.';
      case ActivationOutcome.rateLimited:
        return '少し待ってから、もう一度お試しください。\nPlease wait a moment and try again.';
      case ActivationOutcome.network:
        return '通信できません。ネットワークを確認してください。\nCannot reach the server. Check the network.';
      case ActivationOutcome.server:
        return 'サーバーで問題が起きました。しばらくしてからお試しください。\nServer error. Please try again later.';
      case ActivationOutcome.ok:
        return '';
    }
  }

  Future<void> _submit() async {
    final code = _controller.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await ApiSession.instance.activate(code);
    if (!mounted) return;
    if (outcome == ActivationOutcome.ok) {
      widget.onActivated();
      return;
    }
    setState(() {
      _busy = false;
      _error = _messageFor(outcome);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'タブレットの登録 / Activate this tablet',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  '管理画面で発行した「起動コード」を入力してください。\nEnter the activation code issued in the admin console.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _controller,
                  enabled: !_busy,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                  ),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'ABCD-2345',
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: _busy
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : const Text('登録する / Activate', style: TextStyle(fontSize: 20)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
