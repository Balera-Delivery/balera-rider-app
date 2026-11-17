import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/delivery_service.dart';
import '../../services/support_contact.dart';
import '../../widgets/language_sheet.dart';
import '../../widgets/rider_top_bar.dart';
import '../auth/login_screen.dart';
import '../guide/rider_guide_screen.dart';

/// Account: rider details, vehicle, language, help and log out. (No earnings for now.)
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final DeliveryService _service = DeliveryService();

  @override
  void initState() {
    super.initState();
    _service.addListener(_onUpdate);
    _service.fetchProfile().catchError((_) {});
  }

  @override
  void dispose() {
    _service.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: error ? AppColors.danger : AppColors.success),
    );
  }

  InputDecoration _input(String label, {Widget? suffix}) => InputDecoration(
        labelText: label,
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
      );

  void _editProfile() {
    final p = _service.riderProfile;
    final name = TextEditingController(text: p.fullName);
    final phone = TextEditingController(text: p.phoneNumber);
    final vehicle = TextEditingController(text: p.vehicleType);
    final plate = TextEditingController(text: p.plateNumber);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('editProfile'), style: const TextStyle(fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: _input(tr('fullName'))),
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: _input(tr('phoneNumber'))),
              const SizedBox(height: 10),
              TextField(controller: vehicle, decoration: _input(tr('vehicleType'))),
              const SizedBox(height: 10),
              TextField(controller: plate, decoration: _input(tr('plateNumber'))),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () async {
              if (name.text.trim().isEmpty || phone.text.trim().isEmpty) return;
              try {
                await _service.updateProfile(
                  fullName: name.text.trim(),
                  phoneNumber: phone.text.trim(),
                  vehicleType: vehicle.text.trim(),
                  plateNumber: plate.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _snack(tr('save'));
              } catch (e) {
                if (mounted) _snack(e is ApiException ? e.message : tr('tryAgain'), error: true);
              }
            },
            child: Text(tr('save')),
          ),
        ],
      ),
    );
  }

  void _changePassword() {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    var hide = true;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(tr('changePassword'), style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: current, obscureText: hide, decoration: _input(tr('password'))),
                const SizedBox(height: 10),
                TextField(
                  controller: next,
                  obscureText: hide,
                  decoration: _input(
                    tr('newPassword'),
                    suffix: IconButton(
                      icon: Icon(hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      onPressed: () => setD(() => hide = !hide),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(controller: confirm, obscureText: hide, decoration: _input(tr('confirmPassword'))),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () async {
                if (next.text.length < 6) return setD(() => error = tr('passwordShort'));
                if (next.text != confirm.text) return setD(() => error = tr('passwordsDontMatch'));
                try {
                  await AuthService().changePassword(current.text, next.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) _snack(tr('changePassword'));
                } catch (e) {
                  setD(() => error = e is ApiException ? e.message : tr('tryAgain'));
                }
              },
              child: Text(tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  void _help() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('help'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(SupportContact.phone.isNotEmpty ? SupportContact.phone : tr('supportNotSet'),
                  style: const TextStyle(fontSize: 15, color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    SupportContact.call(context);
                  },
                  icon: const Icon(Icons.call_rounded),
                  label: Text(tr('callSupport'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderGuideScreen()));
                  },
                  icon: const Icon(Icons.help_outline_rounded),
                  label: Text(tr('faq')),
                  style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(tr('logoutQ'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService().logout();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
            child: Text(tr('logout')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _service.riderProfile;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          RiderTopBar(title: tr('account')),
          // Rider card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(color: Color(0xFFEFF6FF), shape: BoxShape.circle),
                      child: const Icon(Icons.person_rounded, size: 32, color: AppColors.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.fullName.isEmpty ? '…' : p.fullName,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                          const SizedBox(height: 2),
                          Text(p.phoneNumber, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr('editProfile'),
                      onPressed: _editProfile,
                      icon: const Icon(Icons.edit_rounded, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),
                _info(tr('vehicle'), p.vehicleType.isEmpty ? '—' : p.vehicleType),
                _info(tr('plate'), p.plateNumber.isEmpty ? '—' : p.plateNumber),
                _info(tr('deliveries'), '${p.totalDeliveries}'),
              ],
            ),
          ),
          // Settings
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _tile(Icons.language_rounded, tr('language'), AppStrings.names[AppStrings.instance.code],
                    () => LanguageSheet.show(context)),
                _divider(),
                _tile(Icons.menu_book_rounded, tr('howItWorks'), null,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderGuideScreen()))),
                _divider(),
                _tile(Icons.headset_mic_rounded, tr('help'),
                    SupportContact.phone.isNotEmpty ? SupportContact.phone : tr('supportNotSet'), _help),
                _divider(),
                _tile(Icons.lock_outline_rounded, tr('changePassword'), null, _changePassword),
                _divider(),
                _tile(Icons.info_outline_rounded, tr('about'), null, () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'Balera Rider',
                    applicationVersion: '1.0.0',
                    applicationIcon: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset('assets/logo/balera_logo.png', width: 48, height: 48),
                    ),
                    children: const [Text('From Bale. Delivered Smart.')],
                  );
                }),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: Text(tr('logout'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.danger, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary))),
            Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ],
        ),
      );

  Widget _divider() => const Divider(height: 1, indent: 56, color: AppColors.border);

  Widget _tile(IconData icon, String title, String? subtitle, VoidCallback onTap) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      subtitle: subtitle == null ? null : Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
    );
  }
}
