import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../providers/auth_provider.dart' as auth_provider;
import '../../core/theme.dart';
import '../../core/motion.dart';
import '../home/home_screen.dart';

/// Lets a user confirm their signup with the 6-digit code from the email,
/// instead of relying on a redirect link (which breaks on localhost/mobile).
class ConfirmEmailScreen extends StatefulWidget {
  final String email;
  const ConfirmEmailScreen({super.key, required this.email});

  @override
  State<ConfirmEmailScreen> createState() => _ConfirmEmailScreenState();
}

class _ConfirmEmailScreenState extends State<ConfirmEmailScreen> {
  final _codeController = TextEditingController();
  final _focusNode = FocusNode();
  bool _busy = false;
  String? _error;
  int _cooldown = 30;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    // The signup email was just sent, so start the resend cooldown.
    _cooldown = 30;
    _runCooldownTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _message(Object e) =>
      e is AuthException ? e.message : e.toString().replaceFirst('Exception: ', '');

  void _startCooldown([int seconds = 30]) {
    _cooldown = seconds;
    _runCooldownTimer();
    setState(() {});
  }

  void _runCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != 6 || _busy) return;
    FocusScope.of(context).unfocus();
    final service = context.read<auth_provider.AuthProvider>().service;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await service.verifySignupOtp(widget.email, code);
      if (!mounted) return;
      successHaptic();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e);
        _codeController.selection =
            TextSelection(baseOffset: 0, extentOffset: _codeController.text.length);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0 || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final service = context.read<auth_provider.AuthProvider>().service;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await service.resendSignupOtp(widget.email);
      if (!mounted) return;
      _startCooldown();
      messenger.showSnackBar(const SnackBar(content: Text('A new code is on its way.')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primary, AppTheme.secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: StaggeredEntrance(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.mark_email_unread_outlined, size: 56, color: scheme.primary),
                      const SizedBox(height: 8),
                      Text('Confirm your email', style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 8),
                      Text(
                        'We sent a 6-digit code to\n${widget.email}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _codeController,
                        focusNode: _focusNode,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 6,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 10),
                        decoration: const InputDecoration(
                          hintText: '000000',
                          counterText: '',
                        ),
                        onChanged: (v) {
                          setState(() {});
                          if (v.length == 6 && !_busy) _verify();
                        },
                      ),
                      AnimatedSize(
                        duration: motionDuration(context, const Duration(milliseconds: 200)),
                        child: _error == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: scheme.error),
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _busy || _codeController.text.length != 6 ? null : _verify,
                        child: _busy
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Confirm email'),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("Didn't get it?", style: Theme.of(context).textTheme.bodyMedium),
                          TextButton(
                            onPressed: _cooldown > 0 || _busy ? null : _resend,
                            child: Text(_cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend code'),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Back to sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
