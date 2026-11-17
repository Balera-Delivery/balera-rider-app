import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../models/delivery_order.dart';
import '../../services/api_client.dart';
import '../../services/delivery_service.dart';
import '../../services/permission_prompt_service.dart';
import '../../services/support_contact.dart';
import '../../widgets/rider_top_bar.dart';
import '../delivery/delivery_details_screen.dart';
import '../delivery/navigation_screen.dart';
import '../delivery/on_the_way_screen.dart';
import '../delivery/otp_verification_screen.dart';
import '../delivery/pickup_confirmation_screen.dart';
import '../guide/rider_guide_screen.dart';

/// Home: online switch + the rider's current orders, each with its next step.
class RiderDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;
  const RiderDashboardScreen({super.key, this.onNavigateTab});

  @override
  State<RiderDashboardScreen> createState() => _RiderDashboardScreenState();
}

class _RiderDashboardScreenState extends State<RiderDashboardScreen> {
  final DeliveryService _service = DeliveryService();
  Timer? _gpsTimer;
  Timer? _syncTimer;
  bool _switching = false;
  String? _acceptingId;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onUpdate);
    _service.refreshAll().catchError((_) {});
    // Real GPS position every 15 s while online (used by the admin map and customer tracking)
    _gpsTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_service.riderProfile.isOnline) _service.sendCurrentLocation();
    });
    // New orders / status changes every 8 s
    _syncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) {
        _service.fetchAssignedDeliveries(silent: true).catchError((_) {});
        _service.fetchActiveDelivery().catchError((_) {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstRunSteps());
  }

  // First login on this phone: show how the app works, then ask for permissions
  Future<void> _firstRunSteps() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(RiderGuideScreen.seenKey) ?? false) && mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderGuideScreen()));
        await prefs.setBool(RiderGuideScreen.seenKey, true);
      }
    } catch (_) {}
    if (mounted) await RiderPermissionPromptService.checkAndPromptPermissions(context);
  }

  @override
  void dispose() {
    _gpsTimer?.cancel();
    _syncTimer?.cancel();
    _service.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  String get _greeting {
    final h = DateTime.now().hour;
    return tr(h < 12 ? 'goodMorning' : (h < 17 ? 'goodAfternoon' : 'goodEvening'));
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: error ? AppColors.danger : AppColors.success),
    );
  }

  Future<void> _toggleOnline(bool value) async {
    if (_switching) return;
    setState(() => _switching = true);
    try {
      await _service.toggleOnlineStatus(value);
      if (value) _service.sendCurrentLocation();
      if (mounted) _snack(tr(value ? 'nowOnline' : 'nowOffline'));
    } catch (e) {
      if (mounted) _snack(e is ApiException ? e.message : tr('tryAgain'), error: true);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _call(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    try {
      await launchUrl(Uri.parse('tel:$clean'));
    } catch (_) {}
  }

  Future<void> _accept(DeliveryOrder order) async {
    setState(() => _acceptingId = order.id);
    try {
      await _service.acceptDelivery(order.id);
      if (!mounted) return;
      _snack(tr('accepted'));
      _open(order.copyWith(status: DeliveryStatus.accepted));
    } catch (e) {
      if (mounted) _snack('${tr('acceptFailed')}: ${e is ApiException ? e.message : e}', error: true);
    } finally {
      if (mounted) setState(() => _acceptingId = null);
    }
  }

  void _open(DeliveryOrder order) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => DeliveryDetailsScreen(order: order)));
  }

  /// The next step for an order, based on where it is in the delivery
  void _nextStep(DeliveryOrder order) {
    Widget? screen;
    switch (order.status) {
      case DeliveryStatus.assigned:
        _accept(order);
        return;
      case DeliveryStatus.accepted:
        screen = NavigationScreen(order: order);
        break;
      case DeliveryStatus.arrivedAtPickup:
        screen = PickupConfirmationScreen(order: order);
        break;
      case DeliveryStatus.pickedUp:
      case DeliveryStatus.onTheWay:
        screen = OnTheWayScreen(order: order);
        break;
      case DeliveryStatus.delivered:
      case DeliveryStatus.arrivedAtLocation:
        screen = OtpVerificationScreen(order: order);
        break;
      default:
        _open(order);
        return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen!));
  }

  String _nextStepLabel(DeliveryStatus s) {
    switch (s) {
      case DeliveryStatus.assigned:
        return tr('accept');
      case DeliveryStatus.accepted:
        return tr('goToPickup');
      case DeliveryStatus.arrivedAtPickup:
        return tr('confirmPickup');
      case DeliveryStatus.pickedUp:
      case DeliveryStatus.onTheWay:
        return tr('continueDelivery');
      case DeliveryStatus.delivered:
      case DeliveryStatus.arrivedAtLocation:
        return tr('verifyCode');
      default:
        return tr('openOrder');
    }
  }

  static String statusKey(DeliveryStatus s) => 'st_${s.name}';

  @override
  Widget build(BuildContext context) {
    final profile = _service.riderProfile;
    final firstName = profile.fullName.trim().split(' ').first;
    // Current orders (the active one first, without duplicates)
    final orders = <DeliveryOrder>[];
    final active = _service.currentDelivery;
    if (active != null) orders.add(active);
    for (final o in _service.activeDeliveries) {
      if (orders.every((x) => x.id != o.id)) orders.add(o);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _service.refreshAll,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            RiderTopBar(
              subtitle: _greeting,
              title: firstName.isEmpty ? '…' : firstName,
              bottom: _onlineCard(profile.isOnline),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                tr('myOrders'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
            ),
            if (orders.isEmpty)
              _emptyState(profile.isOnline)
            else
              for (final o in orders) _orderCard(o),
            Center(
              child: TextButton.icon(
                onPressed: () => SupportContact.call(context),
                icon: const Icon(Icons.headset_mic_rounded, size: 18),
                label: Text(tr('needHelp'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _onlineCard(bool isOnline) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOnline ? const Color(0xFF22C55E) : const Color(0xFFCBD5E1),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(isOnline ? 'online' : 'offline'),
                    style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
                Text(tr(isOnline ? 'onlineHint' : 'offlineHint'),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
              ],
            ),
          ),
          _switching
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                )
              : Switch(
                  value: isOnline,
                  onChanged: _toggleOnline,
                  activeColor: Colors.white,
                  activeTrackColor: const Color(0xFF22C55E),
                ),
        ],
      ),
    );
  }

  Widget _emptyState(bool isOnline) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOnline ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
            ),
            child: Icon(Icons.two_wheeler_rounded, size: 36, color: isOnline ? const Color(0xFF16A34A) : AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          Text(tr('noOrders'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text(tr(isOnline ? 'noOrdersOnline' : 'noOrdersOffline'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _orderCard(DeliveryOrder o) {
    final isNew = o.status == DeliveryStatus.assigned;
    final busy = _acceptingId == o.id;
    final pickupText = o.pickupStops.length > 1
        ? '${o.pickupStops.length} ${tr('restaurants')}: ${o.pickupStops.map((p) => p.name).join(', ')}'
        : o.pickupLocation;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isNew ? AppColors.primary : AppColors.border, width: isNew ? 1.5 : 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _open(o),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(o.displayId,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isNew ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        tr(statusKey(o.status)),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isNew ? const Color(0xFFB45309) : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _routeLine(Icons.storefront_rounded, const Color(0xFF059669), tr('pickup'), pickupText),
                const SizedBox(height: 8),
                _routeLine(Icons.location_on_rounded, AppColors.danger, tr('dropOff'), o.dropoffLocation),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.person_rounded, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(o.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    ),
                    if (o.customerPhone.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _call(o.customerPhone),
                        icon: const Icon(Icons.call_rounded, size: 16),
                        label: Text(tr('call')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF15803D),
                          side: const BorderSide(color: Color(0xFFBBF7D0)),
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: busy ? null : () => _nextStep(o),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isNew ? const Color(0xFF16A34A) : AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : Text(_nextStepLabel(o.status), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _routeLine(IconData icon, Color color, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
              Text(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ],
          ),
        ),
      ],
    );
  }
}
