import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../l10n/app_strings.dart';

/// Bottom sheet to pick English / Afaan Oromoo / Amharic.
class LanguageSheet {
  static void _rebuildAll(BuildContext context) {
    final nav = Navigator.of(context, rootNavigator: true).context as Element;
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }
    nav.visitChildren(mark);
  }

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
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
              Text(tr('chooseLanguage'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              const SizedBox(height: 12),
              for (final code in AppStrings.supported)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: AppStrings.instance.code == code ? const Color(0xFFEFF6FF) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: AppStrings.instance.code == code ? AppColors.primary : AppColors.border,
                        width: AppStrings.instance.code == code ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await AppStrings.instance.setLanguage(code);
                        // Screens that are already open keep their old text unless rebuilt.
                        if (context.mounted) _rebuildAll(context);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(AppStrings.names[code]!,
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                            ),
                            if (AppStrings.instance.code == code)
                              const Icon(Icons.check_circle_rounded, color: AppColors.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
