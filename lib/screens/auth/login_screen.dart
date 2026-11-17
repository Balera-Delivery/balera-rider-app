import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../constants/api_constants.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/delivery_service.dart';
import '../../widgets/language_sheet.dart';
import '../main_shell_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Rider login (phone + password). New riders apply from here.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final phone = _phone.text.trim();
    final password = _password.text;
    if (phone.isEmpty) return setState(() => _error = tr('enterPhone'));
    if (password.isEmpty) return setState(() => _error = tr('enterPassword'));
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await AuthService().login(phone, password);
      if (ok && mounted) {
        DeliveryService().refreshAll().catchError((_) {});
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const MainShellScreen()));
      }
    } catch (e) {
      final msg = e is ApiException ? e.message : e.toString();
      final lower = msg.toLowerCase();
      setState(() => _error = (lower.contains('pending') ? tr('pendingApproval') : msg));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRegister() async {
    final phone = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
    if (phone != null && phone.isNotEmpty && mounted) {
      setState(() {
        _phone.text = phone;
        _password.clear();
      });
    }
  }

  Future<void> _openForgot() async {
    final phone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ForgotPasswordScreen(initialPhone: _phone.text.trim())),
    );
    if (phone != null && phone.isNotEmpty && mounted) {
      setState(() {
        _phone.text = phone;
        _password.clear();
      });
    }
  }

  // Developer builds only: choose the backend address (USB / Wi-Fi)
  void _serverDialog() {
    final url = TextEditingController(text: ApiConstants.activeBaseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server (developer)'),
        content: TextField(controller: url, decoration: const InputDecoration(hintText: 'http://192.168.x.x:5000')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          ElevatedButton(
            onPressed: () async {
              await ApiClient().updateBaseUrl(url.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) setState(() {});
            },
            child: Text(tr('save')),
          ),
        ],
      ),
    );
  }

  InputDecoration _input(String label, IconData icon, {Widget? suffix}) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.primary),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (kDebugMode)
                  TextButton.icon(
                    onPressed: _serverDialog,
                    icon: const Icon(Icons.dns_outlined, size: 16),
                    label: Text(ApiConstants.activeBaseUrl.replaceAll('http://', ''), style: const TextStyle(fontSize: 12)),
                  ),
                TextButton.icon(
                  onPressed: () => LanguageSheet.show(context),
                  icon: const Icon(Icons.language_rounded, size: 18),
                  label: Text(AppStrings.names[AppStrings.instance.code]!),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset('assets/logo/balera_logo.png', width: 110, height: 110),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(tr('welcomeBack'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(tr('riderLogin'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: AppColors.textSecondary)),
            const SizedBox(height: 26),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: _input(tr('phoneNumber'), Icons.phone_outlined),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _password,
              obscureText: _hide,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _login(),
              decoration: _input(
                tr('password'),
                Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _openForgot, child: Text(tr('forgotPassword'))),
            ),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
                child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _loading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(tr('login'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(tr('newRider'), style: const TextStyle(color: AppColors.textSecondary)),
                TextButton(
                  onPressed: _openRegister,
                  child: Text(tr('apply'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
