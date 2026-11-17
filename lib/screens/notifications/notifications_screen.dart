import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../models/notification_model.dart';
import '../../services/delivery_service.dart';
import '../../widgets/rider_top_bar.dart';
import '../delivery/delivery_details_screen.dart';

/// Alerts: the rider's notifications. Tap one to read it in full and open its order.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final DeliveryService _service = DeliveryService();

  @override
  void initState() {
    super.initState();
    _service.addListener(_onUpdate);
    _service.fetchNotifications().catchError((_) {});
  }

  @override
  void dispose() {
    _service.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  IconData _icon(NotificationType t) {
    switch (t) {
      case NotificationType.assignment:
        return Icons.local_shipping_rounded;
      case NotificationType.statusUpdate:
        return Icons.check_circle_outline_rounded;
      case NotificationType.payout:
        return Icons.info_outline_rounded;
      case NotificationType.announcement:
        return Icons.campaign_rounded;
    }
  }

  Color _color(NotificationType t) {
    switch (t) {
      case NotificationType.assignment:
        return AppColors.primary;
      case NotificationType.statusUpdate:
        return AppColors.successDark;
      case NotificationType.payout:
        return const Color(0xFF8B5CF6);
      case NotificationType.announcement:
        return const Color(0xFFF59E0B);
    }
  }

  Future<void> _openOrder(NotificationItem n) async {
    final id = n.relatedDeliveryId;
    if (id == null) return;
    final order = _service.getDeliveryById(id) ?? await _service.fetchDeliveryDetails(id);
    if (order != null && mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DeliveryDetailsScreen(order: order)));
    }
  }

  /// Read the full notification
  void _show(NotificationItem n) {
    _service.markNotificationAsRead(n.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _color(n.type).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_icon(n.type), color: _color(n.type)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(n.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(n.message,
                      style: const TextStyle(fontSize: 15, color: AppColors.textPrimary, height: 1.45)),
                ),
              ),
              const SizedBox(height: 8),
              Text(n.timestamp, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(tr('close')),
                    ),
                  ),
                  if (n.relatedDeliveryId != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openOrder(n);
                        },
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(tr('openOrder'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmClearAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('${tr('clearAll')}?', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _service.clearAllNotifications();
            },
            child: Text(tr('clearAll')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _service.notifications;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Stack(
            children: [
              RiderTopBar(title: tr('notifications'), showBell: false),
              if (canPop)
                Positioned(
                  left: 4,
                  top: MediaQuery.of(context).padding.top + 4,
                  child: IconButton(
                    tooltip: tr('close'),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
            ],
          ),
          if (list.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: TextButton.icon(
                      onPressed: _service.markAllNotificationsAsRead,
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: Text(tr('markAllRead'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  Flexible(
                    child: TextButton.icon(
                      onPressed: _confirmClearAll,
                      icon: const Icon(Icons.delete_sweep_rounded, size: 18, color: AppColors.danger),
                      label: Text(tr('clearAll'),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.danger)),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _service.fetchNotifications,
              child: list.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 90),
                        const Icon(Icons.notifications_off_outlined, size: 60, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(tr('noNotifications'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final n = list[i];
                        final color = _color(n.type);
                        return Dismissible(
                          key: Key('notif_${n.id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(16)),
                            child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                          onDismissed: (_) => _service.deleteNotification(n.id),
                          child: Material(
                            color: n.isRead ? Colors.white : const Color(0xFFF0F7FF),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: n.isRead ? AppColors.border : AppColors.primary.withValues(alpha: 0.3)),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _show(n),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(_icon(n.type), color: color, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  n.title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (!n.isRead)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(n.message,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.3)),
                                          const SizedBox(height: 5),
                                          Text(n.timestamp, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
