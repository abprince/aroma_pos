import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../config/theme.dart';
import '../../services/api_client.dart';

class SettingsScreen extends StatefulWidget {
  final bool firstLaunch;
  const SettingsScreen({super.key, this.firstLaunch = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _authenticated = false;
  bool _testing = false;
  String? _testMessage;
  bool _testOk = false;

  final _urlCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // First launch — auto-authenticate (no manager needed for initial setup)
    _authenticated = widget.firstLaunch;
    _urlCtrl.text = AppConfig.serverUrl ?? '';
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _authenticate() async {
    if (_userCtrl.text.trim().isEmpty || _passCtrl.text.isEmpty) {
      setState(() {
        _testOk = false;
        _testMessage = 'Enter username and password';
      });
      return;
    }
    setState(() => _testing = true);
    try {
      // Save current URL temporarily to authenticate
      final oldUrl = AppConfig.serverUrl;
      if (_urlCtrl.text.trim().isNotEmpty) {
        await AppConfig.setServerUrl(_urlCtrl.text.trim());
      }
      final res = await ApiClient().login(
        _userCtrl.text.trim(),
        _passCtrl.text,
      );
      final role = res['user']['role'] as String? ?? '';
      final allowed = ['Owner', 'Admin', 'Manager'].contains(role);

      if (!allowed) {
        // Restore old URL
        if (oldUrl != null) {
          await AppConfig.setServerUrl(oldUrl);
        }
        setState(() {
          _testOk = false;
          _testMessage =
          'Only managers can change settings. Your role: $role';
        });
        return;
      }

      // Success — save manager token temporarily
      await AppConfig.setSessionToken(res['token'] as String);
      setState(() {
        _authenticated = true;
        _testMessage = null;
      });
    } catch (e) {
      setState(() {
        _testOk = false;
        _testMessage = 'Authentication failed: $e';
      });
    } finally {
      setState(() => _testing = false);
    }
  }

  Future<void> _testConnection() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() {
        _testMessage = 'Please enter a URL';
        _testOk = false;
      });
      return;
    }
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    try {
      await AppConfig.setServerUrl(url);
      final res = await ApiClient().ping();
      if (res['ok'] == true) {
        setState(() {
          _testOk = true;
          _testMessage = 'Connected ✅ (PHP ${res['php'] ?? ''})';
        });
      }
    } catch (e) {
      setState(() {
        _testOk = false;
        _testMessage = 'Failed: $e';
      });
    } finally {
      setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter server URL')),
      );
      return;
    }
    await AppConfig.setServerUrl(url);
    if (!mounted) return;
    if (widget.firstLaunch) {
      Navigator.of(context).pushReplacementNamed('/login');
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstLaunch ? 'Welcome to Aroma POS' : 'Settings'),
        automaticallyImplyLeading: !widget.firstLaunch,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.firstLaunch) ...[
                    const Icon(Icons.settings_applications,
                        size: 64, color: AppColors.primary),
                    const SizedBox(height: 16),
                    const Text(
                      'Configure Server',
                      textAlign: TextAlign.center,
                      style:
                      TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Enter your restaurant server URL to get started.',
                      textAlign: TextAlign.center,
                      style:
                      TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 32),
                  ],
                  if (!_authenticated && !widget.firstLaunch) ...[
                    // ═══ Manager Login Gate ═══
                    const Icon(Icons.lock_outline,
                        size: 56, color: AppColors.primary),
                    const SizedBox(height: 12),
                    const Text(
                      'Manager Access Required',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Only owners, admins, or managers can change server settings.',
                      textAlign: TextAlign.center,
                      style:
                      TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    const Text('Manager Username',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _userCtrl,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        hintText: 'manager_username',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Manager Password',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        hintText: '••••••••',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    if (_testMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _testMessage!,
                          style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _testing ? null : _authenticate,
                      child: _testing
                          ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                          : const Text('Unlock Settings'),
                    ),
                  ] else ...[
                    // ═══ Actual Settings (after auth or first launch) ═══
                    const Text('Server URL',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _urlCtrl,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        hintText: 'https://yourdomain.com/restaurant',
                        prefixIcon: Icon(Icons.link),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _testing ? null : _testConnection,
                      icon: _testing
                          ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2))
                          : const Icon(Icons.wifi_tethering),
                      label: const Text('Test Connection'),
                    ),
                    if (_testMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _testOk
                              ? AppColors.successSoft
                              : AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _testMessage!,
                          style: TextStyle(
                              color: _testOk
                                  ? AppColors.success
                                  : AppColors.danger,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _save,
                      child: const Text('Save & Continue'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}