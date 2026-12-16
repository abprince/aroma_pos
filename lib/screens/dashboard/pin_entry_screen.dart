import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';

class PinEntryScreen extends StatefulWidget {
  const PinEntryScreen({super.key});

  @override
  State<PinEntryScreen> createState() => _PinEntryScreenState();
}

class _PinEntryScreenState extends State<PinEntryScreen> {
  String _pin = '';
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthService>().posUnlock(_pin);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _pin = '';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onDigit(String d) {
    if (_loading) return;
    if (_pin.length >= 4) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == 4) {
      Future.delayed(const Duration(milliseconds: 150), _submit);
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _onClear() {
    setState(() {
      _pin = '';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter PIN')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline,
                      size: 56, color: AppColors.primary),
                  const SizedBox(height: 12),
                  const Text(
                    'Enter your 4-digit PIN',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 20),
                  _PinDots(filled: _pin.length, error: _error != null),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: CircularProgressIndicator(),
                    )
                  else
                    _Keypad(
                      onDigit: _onDigit,
                      onBackspace: _onBackspace,
                      onClear: _onClear,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  final int filled;
  final bool error;

  const _PinDots({required this.filled, required this.error});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (i) {
        final active = i < filled;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 52,
          height: 58,
          decoration: BoxDecoration(
            color: error ? AppColors.dangerSoft : AppColors.bgGray,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: error
                  ? AppColors.danger
                  : active
                  ? AppColors.primary
                  : AppColors.borderLight,
              width: active ? 2 : 1,
            ),
          ),
          child: Center(
            child: active
                ? const Icon(Icons.circle,
                size: 16, color: AppColors.primary)
                : null,
          ),
        );
      }),
    );
  }
}

class _Keypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    Widget key(String label,
        {VoidCallback? onTap, Color? bg, Color? fg, IconData? icon}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Material(
            color: bg ?? AppColors.cardWhite,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Container(
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                alignment: Alignment.center,
                child: icon != null
                    ? Icon(icon, color: fg ?? AppColors.textDark, size: 24)
                    : Text(
                  label,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: fg ?? AppColors.textDark,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [
          key('1', onTap: () => onDigit('1')),
          key('2', onTap: () => onDigit('2')),
          key('3', onTap: () => onDigit('3')),
        ]),
        Row(children: [
          key('4', onTap: () => onDigit('4')),
          key('5', onTap: () => onDigit('5')),
          key('6', onTap: () => onDigit('6')),
        ]),
        Row(children: [
          key('7', onTap: () => onDigit('7')),
          key('8', onTap: () => onDigit('8')),
          key('9', onTap: () => onDigit('9')),
        ]),
        Row(children: [
          key('C',
              onTap: onClear,
              bg: AppColors.warningSoft,
              fg: AppColors.warning),
          key('0', onTap: () => onDigit('0')),
          key('',
              icon: Icons.backspace_outlined,
              onTap: onBackspace,
              bg: AppColors.dangerSoft,
              fg: AppColors.danger),
        ]),
      ],
    );
  }
}