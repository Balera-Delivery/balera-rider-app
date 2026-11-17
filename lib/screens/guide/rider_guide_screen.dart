import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../l10n/app_strings.dart';
import '../../widgets/language_sheet.dart';

/// Shown once after the rider's first login (and from Account → "How the app works"):
/// the 4 steps of a delivery and the most common questions.
class RiderGuideScreen extends StatelessWidget {
  static const seenKey = 'rider_guide_seen_v1';
  const RiderGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.toggle_on_rounded, 'g1t', 'g1d'),
      (Icons.notifications_active_rounded, 'g2t', 'g2d'),
      (Icons.storefront_rounded, 'g3t', 'g3d'),
      (Icons.verified_rounded, 'g4t', 'g4d'),
    ];
    final faqs = [('q1', 'a1'), ('q2', 'a2'), ('q3', 'a3'), ('q4', 'a4')];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset('assets/logo/balera_logo.png', width: 52, height: 52),
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: () => LanguageSheet.show(context),
                        icon: const Icon(Icons.language_rounded, size: 18),
                        label: Text(AppStrings.names[AppStrings.instance.code]!),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(tr('guideTitle'),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textPrimary, height: 1.2)),
                  const SizedBox(height: 4),
                  Text(tr('guideSub'), style: const TextStyle(fontSize: 14.5, color: AppColors.textSecondary)),
                  const SizedBox(height: 18),
                  for (var i = 0; i < steps.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12)),
                            child: Icon(steps[i].$1, color: AppColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${i + 1}. ${tr(steps[i].$2)}',
                                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                                const SizedBox(height: 2),
                                Text(tr(steps[i].$3),
                                    style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.35)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(tr('faq'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < faqs.length; i++) ...[
                          if (i > 0) const Divider(height: 1, color: AppColors.border),
                          Theme(
                            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                              expandedCrossAxisAlignment: CrossAxisAlignment.start,
                              title: Text(tr(faqs[i].$1),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                              children: [
                                Text(tr(faqs[i].$2),
                                    style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(tr('gotIt'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
