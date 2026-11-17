import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:geolocator/geolocator.dart';
import '../constants/api_constants.dart';
import '../models/delivery_order.dart';
import '../models/rider_profile.dart';
import '../models/notification_model.dart';
import 'api_client.dart';

class DeliveryService extends ChangeNotifier {
  static final DeliveryService _instance = DeliveryService._internal();
  factory DeliveryService() => _instance;

  DeliveryService._internal() {
    _initDefaults();
  }

  final ApiClient _apiClient = ApiClient();

  // Screens start loading data while Flutter is still drawing them; telling listeners at that
  // moment crashes the frame ("setState() called during build"), so wait until the frame ends.
  void _notify() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }

  late RiderProfile _riderProfile;
  final List<DeliveryOrder> _deliveries = [];
  final List<DeliveryOrder> _historyDeliveries = [];
  final List<NotificationItem> _notifications = [];
  DeliveryOrder? _currentActiveDelivery;

  bool _isLoadingDeliveries = false;
  bool _isLoadingHistory = false;
  bool _isLoadingProfile = false;
  bool _isLoadingNotifications = false;

  RiderProfile get riderProfile => _riderProfile;
  List<DeliveryOrder> get deliveries => _deliveries;
  List<DeliveryOrder> get historyDeliveries => _historyDeliveries.isNotEmpty
      ? _historyDeliveries
      : _deliveries
          .where((d) =>
              d.status == DeliveryStatus.completed ||
              d.status == DeliveryStatus.delivered ||
              d.status == DeliveryStatus.cancelled)
          .toList();
  List<NotificationItem> get notifications => _notifications;
  bool get isLoadingDeliveries => _isLoadingDeliveries;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isLoadingProfile => _isLoadingProfile;
  bool get isLoadingNotifications => _isLoadingNotifications;

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  List<DeliveryOrder> get activeDeliveries => _deliveries
      .where((d) => d.status != DeliveryStatus.completed && d.status != DeliveryStatus.cancelled)
      .toList();

  List<DeliveryOrder> get upcomingDeliveries =>
      _deliveries.where((d) => d.status == DeliveryStatus.assigned).toList();

  List<DeliveryOrder> get completedDeliveries => _historyDeliveries.isNotEmpty
      ? _historyDeliveries
      : _deliveries.where((d) => d.status == DeliveryStatus.completed).toList();

  List<DeliveryOrder> get cancelledDeliveries =>
      _deliveries.where((d) => d.status == DeliveryStatus.cancelled).toList();

  DeliveryOrder? get currentDelivery => _currentActiveDelivery ?? (activeDeliveries.isNotEmpty ? activeDeliveries.first : null);

  void _initDefaults() {
    // Empty until the real profile loads from the server
    _riderProfile = RiderProfile.empty();
  }

  /// Clears the previous rider's data (call on logout so the next rider never sees it)
  void reset() {
    _initDefaults();
    _deliveries.clear();
    _historyDeliveries.clear();
    _notifications.clear();
    _currentActiveDelivery = null;
    _notify();
  }

  // Refreshes all core datasets when user logs in or pulls to refresh
  Future<void> refreshAll() async {
    await Future.wait([
      fetchProfile(),
      fetchAssignedDeliveries(),
      fetchActiveDelivery(),
      fetchNotifications(),
      fetchDeliveryHistory(),
    ]);
  }

  // 1. Rider Profile (GET /api/v1/rider/profile)
  Future<void> fetchProfile() async {
    _isLoadingProfile = true;
    _notify();
    try {
      final data = await _apiClient.get(ApiConstants.riderProfile);
      if (data is Map<String, dynamic>) {
        _riderProfile = RiderProfile.fromJson(data);
      }
    } catch (_) {
      // Keep existing profile on network failure
    } finally {
      _isLoadingProfile = false;
      _notify();
    }
  }

  // 2. Update Profile (PUT /api/v1/rider/profile)
  Future<bool> updateProfile({
    required String fullName,
    required String phoneNumber,
    required String vehicleType,
    required String plateNumber,
  }) async {
    try {
      final payload = {
        'fullName': fullName.trim(),
        'phoneNumber': phoneNumber.trim(),
        'vehicleInfo': plateNumber.trim().isNotEmpty ? '${vehicleType.trim()} Plate ${plateNumber.trim()}' : vehicleType.trim(),
      };
      await _apiClient.put(ApiConstants.riderProfile, body: payload);
      // Reload so the work numbers (today / totals) stay correct
      await fetchProfile();
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 3. Toggle Online Availability (PUT /api/v1/rider/status)
  Future<void> toggleOnlineStatus(bool online) async {
    final prev = _riderProfile.isOnline;
    _riderProfile.isOnline = online;
    _notify();

    try {
      await _apiClient.put(
        ApiConstants.riderStatus,
        body: {'status': online ? 'ONLINE' : 'OFFLINE'},
      );
    } catch (e) {
      // Revert if API call fails
      _riderProfile.isOnline = prev;
      _notify();
      rethrow;
    }
  }

  /// Sends the phone's REAL position (never a made-up one). Does nothing when location is
  /// off or not allowed, so the map simply keeps the last real position.
  Future<void> sendCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return;
      await updateLocation(pos.latitude, pos.longitude, heading: pos.heading >= 0 ? pos.heading : null);
    } catch (_) {
      // GPS problems must never break the app
    }
  }

  // 4. Update GPS Location (PUT /api/v1/rider/location)
  Future<void> updateLocation(double latitude, double longitude, {double? heading}) async {
    try {
      await _apiClient.put(
        ApiConstants.riderLocation,
        body: {
          'latitude': latitude,
          'longitude': longitude,
          if (heading != null) 'heading': heading,
        },
      );
    } catch (_) {
      // Ignore background heartbeat failures
    }
  }

  // 5. Fetch Assigned Deliveries (GET /api/v1/rider/assigned)
  Future<void> fetchAssignedDeliveries({bool silent = false}) async {
    if (!silent) {
      _isLoadingDeliveries = true;
      _notify();
    }

    try {
      final data = await _apiClient.get(ApiConstants.assignedDeliveries);
      if (data is List) {
        _deliveries.clear();
        for (var item in data) {
          if (item is Map<String, dynamic>) {
            _deliveries.add(DeliveryOrder.fromJson(item));
          }
        }
      }
    } catch (_) {
      // Keep existing cache if network drops
    } finally {
      _isLoadingDeliveries = false;
      _notify();
    }
  }

  // 6. Fetch Active Delivery (GET /api/v1/rider/active)
  Future<void> fetchActiveDelivery() async {
    try {
      final data = await _apiClient.get(ApiConstants.activeDelivery);
      if (data is Map<String, dynamic>) {
        _currentActiveDelivery = DeliveryOrder.fromJson(data);
      } else {
        _currentActiveDelivery = null;
      }
      _notify();
    } catch (_) {
      // Ignore active delivery load error
    }
  }

  // 7. Accept Delivery (POST /api/v1/rider/deliveries/{id}/accept)
  Future<bool> acceptDelivery(String deliveryId) async {
    try {
      await _apiClient.post(ApiConstants.acceptDelivery(deliveryId));
      await fetchAssignedDeliveries();
      await fetchActiveDelivery();
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 8. Reject Delivery (POST /api/v1/rider/deliveries/{id}/reject)
  Future<bool> rejectDelivery(String deliveryId, {String reason = 'Motorcycle maintenance'}) async {
    try {
      await _apiClient.post(
        ApiConstants.rejectDelivery(deliveryId),
        body: {'reason': reason},
      );
      await fetchAssignedDeliveries();
      await fetchActiveDelivery();
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 9. Update Delivery Status (PUT /api/v1/rider/deliveries/{id}/status)
  // Allowed statuses: ACCEPTED, ARRIVED_AT_PICKUP, PICKED_UP, ON_THE_WAY, DELIVERED
  Future<bool> updateDeliveryStatus(String deliveryId, DeliveryStatus newStatus, {String? notes}) async {
    if (newStatus == DeliveryStatus.completed) {
      throw ApiException('Delivery cannot be completed directly. Customer OTP verification is required.');
    }
    try {
      final backendStatus = newStatus.toBackendString();
      await _apiClient.put(
        ApiConstants.updateDeliveryStatus(deliveryId),
        body: {
          'status': backendStatus,
          if (notes != null) 'notes': notes,
        },
      );

      // Local update for instant UI feedback
      final index = _deliveries.indexWhere((d) => d.id == deliveryId);
      if (index != -1) {
        _deliveries[index].status = newStatus;
      }
      if (_currentActiveDelivery != null && _currentActiveDelivery!.id == deliveryId) {
        _currentActiveDelivery!.status = newStatus;
      }
      _notify();

      await fetchActiveDelivery();
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 10. Verify 6-digit OTP to complete delivery (POST /api/v1/rider/deliveries/{id}/verify-otp)
  Future<bool> verifyOtp(String deliveryId, String enteredOtp) async {
    try {
      await _apiClient.post(
        ApiConstants.verifyDeliveryOtp(deliveryId),
        body: {'otpCode': enteredOtp.trim()},
      );

      // Update local state
      final index = _deliveries.indexWhere((d) => d.id == deliveryId);
      if (index != -1) {
        _deliveries[index].status = DeliveryStatus.completed;
      }
      if (_currentActiveDelivery != null && _currentActiveDelivery!.id == deliveryId) {
        _currentActiveDelivery = null;
      }

      _notify();
      await Future.wait([fetchDeliveryHistory(), fetchAssignedDeliveries(), fetchProfile()]);
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 10b. Verify QR Code Token to complete delivery (POST /api/v1/rider/deliveries/{id}/verify-qr)
  Future<bool> verifyQrCode(String deliveryId, String qrCodeToken) async {
    try {
      await _apiClient.post(
        ApiConstants.verifyDeliveryQr(deliveryId),
        body: {'qrCodeToken': qrCodeToken.trim()},
      );

      // Update local state
      final index = _deliveries.indexWhere((d) => d.id == deliveryId);
      if (index != -1) {
        _deliveries[index].status = DeliveryStatus.completed;
      }
      if (_currentActiveDelivery != null && _currentActiveDelivery!.id == deliveryId) {
        _currentActiveDelivery = null;
      }

      _notify();
      await Future.wait([fetchDeliveryHistory(), fetchAssignedDeliveries(), fetchProfile()]);
      return true;
    } catch (e) {
      rethrow;
    }
  }

  // 11. Fetch Delivery History (GET /api/v1/rider/history)
  Future<void> fetchDeliveryHistory({int page = 1, int limit = 20}) async {
    _isLoadingHistory = true;
    _notify();

    try {
      final data = await _apiClient.get(
        ApiConstants.riderHistory,
        queryParameters: {'page': page, 'limit': limit},
      );

      if (data is Map<String, dynamic> && data['deliveries'] is List) {
        final list = data['deliveries'] as List;
        _historyDeliveries.clear();
        for (var item in list) {
          if (item is Map<String, dynamic>) {
            _historyDeliveries.add(DeliveryOrder.fromJson(item));
          }
        }
      }
    } catch (_) {
      // Keep existing history
    } finally {
      _isLoadingHistory = false;
      _notify();
    }
  }

  // 12. Fetch Notifications (GET /api/v1/rider/notifications)
  Future<void> fetchNotifications({int page = 1, int limit = 20}) async {
    _isLoadingNotifications = true;
    _notify();

    try {
      final data = await _apiClient.get(
        ApiConstants.riderNotifications,
        queryParameters: {'page': page, 'limit': limit},
      );

      if (data is Map<String, dynamic> && data['notifications'] is List) {
        final list = data['notifications'] as List;
        _notifications.clear();
        for (var item in list) {
          if (item is Map<String, dynamic>) {
            _notifications.add(NotificationItem.fromJson(item));
          }
        }
      }
    } catch (_) {
      // Keep existing notifications
    } finally {
      _isLoadingNotifications = false;
      _notify();
    }
  }

  // 13. Mark Single Notification as Read (PUT /api/v1/notifications/{id}/read)
  Future<void> markNotificationAsRead(String id) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index].isRead = true;
      _notify();
    }

    try {
      await _apiClient.put(ApiConstants.markNotificationRead(id));
    } catch (_) {}
  }

  // 14. Mark All Notifications as Read (PUT /api/v1/notifications/read-all)
  Future<void> markAllNotificationsAsRead() async {
    for (var n in _notifications) {
      n.isRead = true;
    }
    _notify();

    try {
      await _apiClient.put(ApiConstants.markAllNotificationsRead);
    } catch (_) {}
  }

  // 15. Delete Single Notification (DELETE /api/v1/notifications/{id})
  Future<void> deleteNotification(String id) async {
    _notifications.removeWhere((n) => n.id == id);
    _notify();
    try {
      await _apiClient.delete(ApiConstants.deleteNotification(id));
    } catch (_) {}
  }

  // 16. Clear All Notifications (DELETE /api/v1/notifications)
  Future<void> clearAllNotifications() async {
    _notifications.clear();
    _notify();
    try {
      await _apiClient.delete(ApiConstants.clearAllNotifications);
    } catch (_) {}
  }

  Future<DeliveryOrder?> fetchDeliveryDetails(String id) async {
    try {
      final data = await _apiClient.get(ApiConstants.deliveryDetails(id));
      if (data is Map<String, dynamic>) {
        final order = DeliveryOrder.fromJson(data);
        final index = _deliveries.indexWhere((d) => d.id == id);
        if (index != -1) {
          _deliveries[index] = order;
        }
        if (_currentActiveDelivery?.id == id) {
          _currentActiveDelivery = order;
        }
        _notify();
        return order;
      }
    } catch (_) {}
    return null;
  }

  DeliveryOrder? getDeliveryById(String id) {
    try {
      return _deliveries.firstWhere((d) => d.id == id);
    } catch (_) {
      try {
        return _historyDeliveries.firstWhere((d) => d.id == id);
      } catch (_) {
        return null;
      }
    }
  }
}
