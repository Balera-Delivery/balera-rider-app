import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/delivery_service.dart';
import '../screens/notifications/notifications_screen.dart';
import 'language_sheet.dart';

/// Blue top bar, same look as the customer app:
/// round logo, greeting (or page title), language button and bell with unread badge.
class RiderTopBar extends StatelessWidget {
  /// Big line (rider name on Home, page name on other tabs)
  final String title;
  /// Small line above the title (greeting on Home)
  final String? subtitle;
  /// Extra content under the title row (e.g. the Online switch on Home)
  final Widget? bottom;
  final bool showBell;

  const RiderTopBar({super.key, required this.title, this.subtitle, this.bottom, this.showBell = true});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0052EA), Color(0xFF0D5BFF), Color(0xFF1E67FF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(26), bottomRight: Radius.circular(26)),
        boxShadow: [BoxShadow(color: Color(0x350D50DB), blurRadius: 16, offset: Offset(0, 6))],
      ),
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, bottom == null ? 18 : 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Round logo, filled edge to edge (same as the customer app)
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0A2668),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: ClipOval(
                  child: Transform.scale(
                    scale: 1.12,
                    child: Image.asset('assets/logo/balera_logo.png', fit: BoxFit.cover, width: 38, height: 38, cacheWidth: 152),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != null)
                      Text(subtitle!,
                          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.88))),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.2),
                    ),
                  ],
                ),
              ),
              // Language
              _RoundButton(
                tooltip: tr('language'),
                onTap: () => LanguageSheet.show(context),
                child: Text(
                  AppStrings.instance.code.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              if (showBell) ...[
                const SizedBox(width: 8),
                ListenableBuilder(
                  listenable: DeliveryService(),
                  builder: (context, _) {
                    final unread = DeliveryService().unreadNotificationCount;
                    return _RoundButton(
                      tooltip: tr('notifications'),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 22),
                          if (unread > 0)
                            Positioned(
                              right: -6,
                              top: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                constraints: const BoxConstraints(minWidth: 16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                                child: Text(
                                  unread > 9 ? '9+' : '$unread',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 14),
            bottom!,
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  const _RoundButton({required this.child, required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.16),
        shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.35))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Center(child: child)),
        ),
      ),
    );
  }
}
