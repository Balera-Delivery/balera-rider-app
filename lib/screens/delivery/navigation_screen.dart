import '../../l10n/app_strings.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_styles.dart';
import '../../models/delivery_order.dart';
import '../../services/delivery_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/route_map_painter.dart';
import 'pickup_confirmation_screen.dart';

/// Rider is on the way to the pickup. Shows the real route points on the map, the real
/// distance from the phone's GPS, and opens Google Maps for turn-by-turn directions.
class NavigationScreen extends StatefulWidget {
  final DeliveryOrder order;

  const NavigationScreen({super.key, required this.order});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  StreamSubscription<Position>? _gpsSub;
  double? _metersToPickup;
  bool _isSaving = false;

  DeliveryOrder get order => widget.order;

  String get _pickupName => order.pickupStops.isNotEmpty ? order.pickupStops.first.name : order.pickupLocation;
  String get _pickupAddress => order.pickupStops.isNotEmpty ? order.pickupStops.first.address : '';

  @override
  void initState() {
    super.initState();
    _startDistance();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    super.dispose();
  }

  Future<void> _startDistance() async {
    final lat = order.pickupLatitude;
    final lng = order.pickupLongitude;
    if (lat == null || lng == null) return;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      // Show a distance right away, then keep it updated while the rider moves
      final now = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
          ).catchError((_) => Future<Position>.error('no fix'));
      if (mounted) {
        setState(() => _metersToPickup = Geolocator.distanceBetween(now.latitude, now.longitude, lat, lng));
      }
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
      ).listen((p) {
        if (!mounted) return;
        setState(() => _metersToPickup = Geolocator.distanceBetween(p.latitude, p.longitude, lat, lng));
      }, onError: (_) {});
    } catch (_) {}
  }

  String get _distanceText {
    final m = _metersToPickup;
    if (m == null) return '—';
    return m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';
  }

  Future<void> _openDirections() async {
    final lat = order.pickupLatitude;
    final lng = order.pickupLongitude;
    final target = (lat != null && lng != null)
        ? '$lat,$lng'
        : Uri.encodeComponent('$_pickupName ${_pickupAddress.isNotEmpty ? _pickupAddress : 'Bale Robe'}');
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$target&travelmode=driving');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('noMaps'))),
      );
    }
  }

  Future<void> _arrivedAtPickup() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await DeliveryService().updateDeliveryStatus(
        order.id,
        DeliveryStatus.arrivedAtPickup,
        notes: 'Rider arrived at pickup location',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PickupConfirmationScreen(order: order)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update the order: ${e.toString().replaceAll('ApiException: ', '')}'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stopsCount = order.pickupStops.length;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Map with the real pickup / drop-off points and the rider's GPS position
          Positioned.fill(
            child: RouteMapWidget(
              pickupLat: order.pickupLatitude,
              pickupLng: order.pickupLongitude,
              destinationLat: order.destinationLatitude,
              destinationLng: order.destinationLongitude,
              controlsBottom: 260 + MediaQuery.of(context).padding.bottom,
            ),
          ),

          // Back button
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            child: Container(
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: AppStyles.cardShadow),
              child: IconButton(
                tooltip: tr('back'),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),

          // Where to go
          Positioned(
            top: MediaQuery.of(context).padding.top + 68,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(
                color: AppColors.navigationBanner,
                borderRadius: AppStyles.radiusLarge,
                boxShadow: [
                  BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stopsCount > 1 ? 'Go to pickup 1 of $stopsCount' : tr('goToPickup'),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _pickupName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        if (_pickupAddress.isNotEmpty)
                          Text(
                            _pickupAddress,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.9)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom card: real distance, directions, arrived
          Positioned(
            bottom: 24 + MediaQuery.of(context).padding.bottom,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppStyles.radiusLarge,
                boxShadow: [
                  BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8)),
                ],
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _distanceText,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                            ),
                            Text(
                              _metersToPickup == null ? tr('gpsHint') : tr('distanceHint'),
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openDirections,
                        icon: const Icon(Icons.directions_rounded, size: 18),
                        label: Text(tr('directions')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary, width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: _isSaving ? tr('saving') : tr('atPickup'),
                    icon: Icons.check_circle_outline_rounded,
                    backgroundColor: AppColors.primary,
                    height: 48,
                    onPressed: _isSaving ? null : _arrivedAtPickup,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
