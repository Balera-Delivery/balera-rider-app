import 'dart:math' as math;
import 'package:intl/intl.dart';

/// One restaurant (or sender address) the rider must pick up from, with its dishes.
class PickupStop {
  final String name;
  final String address;
  final String phone;
  final List<String> items; // e.g. "2 × Shiro"
  final double? latitude;
  final double? longitude;

  const PickupStop({
    required this.name,
    this.address = '',
    this.phone = '',
    this.items = const [],
    this.latitude,
    this.longitude,
  });
}

enum DeliveryStatus {
  assigned,
  accepted,
  arrivedAtPickup,
  pickedUp,
  onTheWay,
  arrivedAtLocation,
  delivered,
  completed,
  cancelled,
}

extension DeliveryStatusExtension on DeliveryStatus {
  String get displayName {
    switch (this) {
      case DeliveryStatus.assigned:
        return 'Assigned';
      case DeliveryStatus.accepted:
        return 'Accepted';
      case DeliveryStatus.arrivedAtPickup:
        return 'Arrived at Pickup';
      case DeliveryStatus.pickedUp:
        return 'Picked Up';
      case DeliveryStatus.onTheWay:
        return 'On The Way';
      case DeliveryStatus.arrivedAtLocation:
        return 'Arrived at Location';
      case DeliveryStatus.delivered:
        return 'Delivered';
      case DeliveryStatus.completed:
        return 'Completed';
      case DeliveryStatus.cancelled:
        return 'Cancelled';
    }
  }

  String toBackendString() {
    switch (this) {
      case DeliveryStatus.assigned:
        return 'ASSIGNED';
      case DeliveryStatus.accepted:
        return 'ACCEPTED';
      case DeliveryStatus.arrivedAtPickup:
        return 'ARRIVED_AT_PICKUP';
      case DeliveryStatus.pickedUp:
        return 'PICKED_UP';
      case DeliveryStatus.onTheWay:
        return 'ON_THE_WAY';
      case DeliveryStatus.arrivedAtLocation:
      case DeliveryStatus.delivered:
        return 'DELIVERED';
      case DeliveryStatus.completed:
        return 'COMPLETED';
      case DeliveryStatus.cancelled:
        return 'CANCELLED';
    }
  }

  static DeliveryStatus fromBackendString(String? status) {
    if (status == null) return DeliveryStatus.assigned;
    switch (status.toUpperCase()) {
      case 'PENDING':
      case 'ASSIGNED':
        return DeliveryStatus.assigned;
      case 'ACCEPTED':
        return DeliveryStatus.accepted;
      case 'ARRIVED_AT_PICKUP':
        return DeliveryStatus.arrivedAtPickup;
      case 'PICKED_UP':
        return DeliveryStatus.pickedUp;
      case 'ON_THE_WAY':
        return DeliveryStatus.onTheWay;
      case 'DELIVERED':
        return DeliveryStatus.delivered;
      case 'COMPLETED':
        return DeliveryStatus.completed;
      case 'CANCELLED':
        return DeliveryStatus.cancelled;
      default:
        return DeliveryStatus.assigned;
    }
  }
}

class DeliveryOrder {
  final String id;
  final String trackingCode;
  final String assignedTime;
  final String pickupLocation;
  final String pickupAddressDetails;
  final String pickupPhone;
  final String dropoffLocation;
  final String dropoffAddressDetails;
  final String dropoffPhone;
  final String eta;
  final String distance;
  final String itemType;
  final String itemDescription;
  final String customerName;
  final String customerPhone;
  final String receiverName;
  final String receiverPhone;
  final String specialInstructions;
  final double paymentAmount;
  DeliveryStatus status;
  final String otpCode;
  final String? qrCodeToken;
  String? completedAt;
  final String date;
  final bool isUpcoming;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? destinationLatitude;
  final double? destinationLongitude;
  /// Every restaurant to pick up from (food orders; several for multi-restaurant carts)
  final List<PickupStop> pickupStops;

  String get displayId => trackingCode.isNotEmpty ? trackingCode : id;

  DeliveryOrder({
    required this.id,
    this.trackingCode = '',
    required this.assignedTime,
    required this.pickupLocation,
    required this.pickupAddressDetails,
    required this.pickupPhone,
    required this.dropoffLocation,
    required this.dropoffAddressDetails,
    required this.dropoffPhone,
    required this.eta,
    required this.distance,
    required this.itemType,
    required this.itemDescription,
    required this.customerName,
    required this.customerPhone,
    required this.receiverName,
    required this.receiverPhone,
    required this.specialInstructions,
    required this.paymentAmount,
    required this.status,
    required this.otpCode,
    this.qrCodeToken,
    this.completedAt,
    required this.date,
    this.isUpcoming = false,
    this.pickupLatitude,
    this.pickupLongitude,
    this.destinationLatitude,
    this.destinationLongitude,
    this.pickupStops = const [],
  });

  factory DeliveryOrder.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString()).toLocal();
      } catch (_) {
        return null;
      }
    }

    double? toDouble(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
    String str(dynamic v) => v?.toString().trim() ?? '';

    final createdAt = parseDate(json['createdAt']) ?? DateTime.now();
    final updatedAt = parseDate(json['updatedAt']);
    final timeFormatter = DateFormat('hh:mm a');
    final dateFormatter = DateFormat('MMM dd, yyyy');

    final customer = json['customer'] is Map ? Map<String, dynamic>.from(json['customer'] as Map) : null;
    final customerName = str(customer?['fullName']).isNotEmpty
        ? str(customer?['fullName'])
        : (str(json['customerName']).isNotEmpty ? str(json['customerName']) : 'Customer');
    final customerPhone = str(customer?['phoneNumber']).isNotEmpty
        ? str(customer?['phoneNumber'])
        : str(json['customerPhone']);

    // Pickup stops: one per restaurant in the order (dishes grouped by restaurant)
    final orderObj = json['order'] is Map ? Map<String, dynamic>.from(json['order'] as Map) : null;
    final mainRestaurant = orderObj?['restaurant'] is Map ? Map<String, dynamic>.from(orderObj!['restaurant'] as Map) : null;
    final items = orderObj?['items'] is List ? (orderObj!['items'] as List) : const [];
    final stopsByKey = <String, Map<String, dynamic>>{};
    final itemsByKey = <String, List<String>>{};
    for (final raw in items) {
      if (raw is! Map) continue;
      final it = Map<String, dynamic>.from(raw);
      final r = it['restaurant'] is Map ? Map<String, dynamic>.from(it['restaurant'] as Map) : mainRestaurant;
      final name = str(r?['name']).isNotEmpty ? str(r?['name']) : str(it['restaurantName']);
      final key = str(it['restaurantId']).isNotEmpty ? str(it['restaurantId']) : (name.isNotEmpty ? name : 'restaurant');
      stopsByKey.putIfAbsent(key, () => {...?r, 'name': name});
      final qty = (it['quantity'] as num?)?.toInt() ?? 1;
      itemsByKey.putIfAbsent(key, () => []).add('$qty × ${str(it['name'])}');
    }
    if (stopsByKey.isEmpty && mainRestaurant != null) {
      stopsByKey['main'] = mainRestaurant;
    }
    final pickupStops = stopsByKey.entries
        .map((e) => PickupStop(
              name: str(e.value['name']).isNotEmpty ? str(e.value['name']) : 'Restaurant',
              address: str(e.value['address']),
              phone: str(e.value['phone1']),
              items: itemsByKey[e.key] ?? const [],
              latitude: toDouble(e.value['latitude']),
              longitude: toDouble(e.value['longitude']),
            ))
        .toList();
    final isFood = pickupStops.isNotEmpty;

    final rawPickup = str(json['pickupLocation']);
    final pickup = pickupStops.length > 1
        ? '${pickupStops.length} restaurants: ${pickupStops.map((p) => p.name).join(', ')}'
        : pickupStops.length == 1
            ? '${pickupStops.first.name}${pickupStops.first.address.isNotEmpty ? ' (${pickupStops.first.address})' : ''}'
            : (rawPickup.isNotEmpty ? rawPickup : 'Pickup address not set');
    // Food: call the restaurant. Package: the sender is the customer.
    final pickupPhone = isFood ? pickupStops.first.phone : customerPhone;

    final destination = str(json['destination']).isNotEmpty ? str(json['destination']) : 'Drop-off address not set';
    final recName = str(json['receiverName']).isNotEmpty ? str(json['receiverName']) : customerName;
    final rawRecPhone = str(json['receiverPhone']).isNotEmpty ? str(json['receiverPhone']) : str(json['dropoffPhone']);
    final recPhone = rawRecPhone.isNotEmpty ? rawRecPhone : customerPhone;

    final parsedStatus = DeliveryStatusExtension.fromBackendString(json['status']?.toString());
    final rawId = str(json['id']).isNotEmpty ? str(json['id']) : str(json['trackingCode']);
    final rawTracking = str(json['trackingCode']).isNotEmpty ? str(json['trackingCode']) : rawId;

    final pickupLat = toDouble(json['pickupLatitude']) ?? (pickupStops.isNotEmpty ? pickupStops.first.latitude : null);
    final pickupLng = toDouble(json['pickupLongitude']) ?? (pickupStops.isNotEmpty ? pickupStops.first.longitude : null);
    final destLat = toDouble(json['destinationLatitude']);
    final destLng = toDouble(json['destinationLongitude']);

    // Straight-line distance between pickup and drop-off (only when both points are known)
    String distance = '';
    if (pickupLat != null && pickupLng != null && destLat != null && destLng != null) {
      const r = 6371.0;
      double rad(double d) => d * math.pi / 180;
      final dLat = rad(destLat - pickupLat);
      final dLng = rad(destLng - pickupLng);
      final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
          math.cos(rad(pickupLat)) * math.cos(rad(destLat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
      final km = 2 * r * math.asin(math.sqrt(h));
      distance = km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';
    }

    final itemDescription = str(json['itemDescription']).isNotEmpty
        ? str(json['itemDescription'])
        : (pickupStops.expand((p) => p.items).join(', '));
    final isFinished = parsedStatus == DeliveryStatus.completed || parsedStatus == DeliveryStatus.delivered;

    return DeliveryOrder(
      id: rawId,
      trackingCode: rawTracking,
      assignedTime: timeFormatter.format(createdAt),
      pickupLocation: pickup,
      pickupAddressDetails: pickup,
      pickupPhone: pickupPhone,
      dropoffLocation: destination,
      dropoffAddressDetails: destination,
      dropoffPhone: recPhone,
      eta: '',
      distance: distance,
      itemType: str(json['itemType']).isNotEmpty ? str(json['itemType']) : (isFood ? 'Food' : 'Package'),
      itemDescription: itemDescription,
      customerName: customerName,
      customerPhone: customerPhone,
      receiverName: recName,
      receiverPhone: recPhone,
      specialInstructions: str(json['specialInstructions']),
      // Rider earning per delivery (the server counts 50 ETB when no fee was saved)
      paymentAmount: toDouble(json['riderFee']) ?? 50.0,
      status: parsedStatus,
      // The customer's OTP / QR are never sent to the rider (the customer must show them)
      otpCode: '',
      qrCodeToken: null,
      completedAt: isFinished ? timeFormatter.format(updatedAt ?? createdAt) : null,
      date: '${dateFormatter.format(createdAt)} • ${timeFormatter.format(createdAt)}',
      isUpcoming: parsedStatus == DeliveryStatus.assigned,
      pickupLatitude: pickupLat,
      pickupLongitude: pickupLng,
      destinationLatitude: destLat,
      destinationLongitude: destLng,
      pickupStops: pickupStops,
    );
  }

  DeliveryOrder copyWith({
    String? id,
    String? trackingCode,
    String? assignedTime,
    String? pickupLocation,
    String? pickupAddressDetails,
    String? pickupPhone,
    String? dropoffLocation,
    String? dropoffAddressDetails,
    String? dropoffPhone,
    String? eta,
    String? distance,
    String? itemType,
    String? itemDescription,
    String? customerName,
    String? customerPhone,
    String? receiverName,
    String? receiverPhone,
    String? specialInstructions,
    double? paymentAmount,
    DeliveryStatus? status,
    String? otpCode,
    String? completedAt,
    String? date,
    bool? isUpcoming,
    double? pickupLatitude,
    double? pickupLongitude,
    double? destinationLatitude,
    double? destinationLongitude,
  }) {
    return DeliveryOrder(
      id: id ?? this.id,
      trackingCode: trackingCode ?? this.trackingCode,
      assignedTime: assignedTime ?? this.assignedTime,
      pickupLocation: pickupLocation ?? this.pickupLocation,
      pickupAddressDetails: pickupAddressDetails ?? this.pickupAddressDetails,
      pickupPhone: pickupPhone ?? this.pickupPhone,
      dropoffLocation: dropoffLocation ?? this.dropoffLocation,
      dropoffAddressDetails: dropoffAddressDetails ?? this.dropoffAddressDetails,
      dropoffPhone: dropoffPhone ?? this.dropoffPhone,
      eta: eta ?? this.eta,
      distance: distance ?? this.distance,
      itemType: itemType ?? this.itemType,
      itemDescription: itemDescription ?? this.itemDescription,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      paymentAmount: paymentAmount ?? this.paymentAmount,
      status: status ?? this.status,
      otpCode: otpCode ?? this.otpCode,
      completedAt: completedAt ?? this.completedAt,
      date: date ?? this.date,
      isUpcoming: isUpcoming ?? this.isUpcoming,
      pickupLatitude: pickupLatitude ?? this.pickupLatitude,
      pickupLongitude: pickupLongitude ?? this.pickupLongitude,
      destinationLatitude: destinationLatitude ?? this.destinationLatitude,
      destinationLongitude: destinationLongitude ?? this.destinationLongitude,
      pickupStops: pickupStops,
    );
  }
}
