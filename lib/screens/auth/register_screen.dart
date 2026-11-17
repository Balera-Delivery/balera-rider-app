import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../widgets/language_sheet.dart';

/// New rider application: name, phone, vehicle type + plate, password (twice).
/// The account waits for the Balera team's approval; there is no code step.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _plate = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _vehicle;
  bool _hide = true;
  bool _saving = false;
  String? _error;

  static const _vehicles = ['Motorcycle', 'Bajaj', 'Bicycle', 'Car'];

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _plate, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AuthService().registerRider(
        fullName: _name.text.trim(),
        phoneNumber: _phone.text.trim(),
        password: _password.text,
        email: _email.text.trim(),
        vehicleInfo: '${_vehicle!} Plate ${_plate.text.trim().toUpperCase()}',
      );
      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          icon: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 48),
          title: Text(tr('applied'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
          content: Text(tr('appliedHint'), textAlign: TextAlign.center),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                child: Text(tr('ok')),
              ),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, _phone.text.trim());
    } catch (e) {
      setState(() => _error = e is ApiException ? e.message : tr('tryAgain'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? tr('required') : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(tr('applyTitle'), style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => LanguageSheet.show(context),
            icon: const Icon(Icons.language_rounded, size: 18),
            label: Text(AppStrings.instance.code.toUpperCase()),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(tr('applyHint'), style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: _input(tr('fullName'), Icons.person_outline_rounded),
                validator: (v) => (v == null || v.trim().length < 2) ? tr('required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: _input(tr('phoneNumber'), Icons.phone_outlined),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                  return digits.length < 9 ? tr('enterPhone') : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: _input(tr('email'), Icons.mail_outline_rounded),
                validator: (v) {
                  final t = (v ?? '').trim();
                  return t.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : tr('required');
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _vehicle,
                decoration: _input(tr('vehicleType'), Icons.two_wheeler_rounded),
                items: [for (final v in _vehicles) DropdownMenuItem(value: v, child: Text(v))],
                onChanged: (v) => setState(() => _vehicle = v),
                validator: (v) => v == null ? tr('required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _plate,
                textCapitalization: TextCapitalization.characters,
                decoration: _input(tr('plateNumber'), Icons.pin_outlined),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                decoration: _input(
                  tr('password'),
                  Icons.lock_outline_rounded,
                  suffix: IconButton(
                    icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) => (v ?? '').length < 6 ? tr('passwordShort') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                decoration: _input(tr('confirmPassword'), Icons.lock_outline_rounded),
                validator: (v) => v != _password.text ? tr('passwordsDontMatch') : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Text(tr('submit'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
