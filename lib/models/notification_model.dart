import 'package:intl/intl.dart';
import '../l10n/app_strings.dart';

enum NotificationType {
  assignment,
  statusUpdate,
  payout,
  announcement,
}

class NotificationItem {
  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationType type;
  bool isRead;
  final String? relatedDeliveryId;

  NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.type,
    this.isRead = false,
    this.relatedDeliveryId,
  });

  /// Shown as "Just now" / "5 min ago", in the current language.
  String get timestamp {
    final diff = DateTime.now().difference(createdAt);
    String timeAgo;
    if (diff.inMinutes < 1) {
      timeAgo = tr('justNow');
    } else if (diff.inMinutes < 60) {
      timeAgo = tr('minAgo').replaceAll('{n}', '${diff.inMinutes}');
    } else if (diff.inHours < 24) {
      timeAgo = tr('hrAgo').replaceAll('{n}', '${diff.inHours}');
    } else {
      timeAgo = DateFormat('MMM dd, hh:mm a').format(createdAt);
    }

    return timeAgo;
  }

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    DateTime createdAt = DateTime.now();
    if (json['createdAt'] != null) {
      try {
        createdAt = DateTime.parse(json['createdAt'].toString()).toLocal();
      } catch (_) {}
    }

    final titleLower = (json['title']?.toString() ?? '').toLowerCase();
    NotificationType nType = NotificationType.announcement;
    if (titleLower.contains('assign')) {
      nType = NotificationType.assignment;
    } else if (titleLower.contains('status') || titleLower.contains('order') || titleLower.contains('pickup') || titleLower.contains('delivered')) {
      nType = NotificationType.statusUpdate;
    } else if (titleLower.contains('payout') || titleLower.contains('payment') || titleLower.contains('earning')) {
      nType = NotificationType.payout;
    }

    final metadata = json['metadata'] is Map ? json['metadata'] as Map<String, dynamic> : null;
    // The order's internal id first (that is what the order list uses), else its code
    final relId = metadata?['deliveryId']?.toString() ?? metadata?['trackingCode']?.toString();

    return NotificationItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? '',
      createdAt: createdAt,
      type: nType,
      isRead: json['isRead'] == true,
      relatedDeliveryId: relId,
    );
  }
}
