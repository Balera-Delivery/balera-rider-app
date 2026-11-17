import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../models/delivery_order.dart';
import '../../services/delivery_service.dart';
import '../../widgets/rider_top_bar.dart';

/// History: the rider's finished deliveries (newest first). Tap one for its details.
class DeliveryHistoryScreen extends StatefulWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  State<DeliveryHistoryScreen> createState() => _DeliveryHistoryScreenState();
}

class _DeliveryHistoryScreenState extends State<DeliveryHistoryScreen> {
  final DeliveryService _service = DeliveryService();

  @override
  void initState() {
    super.initState();
    _service.addListener(_onUpdate);
    _service.fetchDeliveryHistory().catchError((_) {});
  }

  @override
  void dispose() {
    _service.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  void _showDetails(DeliveryOrder o) {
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
                  Expanded(
                    child: Text(o.displayId,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  ),
                  _statusChip(o.status),
                ],
              ),
              const SizedBox(height: 14),
              _row(tr('date'), o.date),
              _row(tr('customer'), o.customerName),
              _row(tr('type'), o.pickupStops.isNotEmpty ? tr('food') : tr('package')),
              _row(tr('pickup'), o.pickupLocation),
              _row(tr('dropOff'), o.dropoffLocation),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(tr('close'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(DeliveryStatus s) {
    final cancelled = s == DeliveryStatus.cancelled;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cancelled ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        tr('st_${s.name}'),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: cancelled ? AppColors.danger : const Color(0xFF15803D),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _service.historyDeliveries;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          RiderTopBar(title: tr('history')),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _service.fetchDeliveryHistory,
              child: list.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 90),
                        const Icon(Icons.receipt_long_outlined, size: 60, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(tr('noHistory'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final o = list[i];
                        return Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _showDetails(o),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(o.displayId,
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                                      ),
                                      _statusChip(o.status),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on_rounded, size: 16, color: AppColors.danger),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(o.dropoffLocation,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(o.date, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                ],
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
