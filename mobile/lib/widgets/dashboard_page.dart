import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../services/auth.dart';
import '../utils/format.dart';
import 'avatar.dart';
import 'brand.dart';
import 'motion.dart';
import 'notification_bell.dart';
import 'profile_sheet.dart';
import 'section.dart';

/// One number in the page header, e.g. "3 Waiting for host".
class StatItem {
  const StatItem(this.icon, this.label, this.value, this.color);

  final IconData icon;
  final String label;
  final String value;
  final Color color;
}

/// Page frame used by every staff screen:
/// an animated gradient header (user, bell, sign out, title, stats) and a list of sections.
/// Sections slide in one after another; pull down to refresh.
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.title,
    required this.children,
    required this.onRefresh,
    this.subtitle,
    this.stats = const [],
    this.loading = false,
    this.error,
    this.floatingActionButton,
  });

  final String title;
  final String? subtitle;
  final List<StatItem> stats;
  final List<Widget> children;
  final Future<void> Function() onRefresh;
  final bool loading;
  final String? error;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The buttons pop in once the page has loaded.
      floatingActionButton: floatingActionButton == null
          ? null
          : AnimatedScale(
              scale: loading ? 0 : 1,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              child: floatingActionButton,
            ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _Header(title: title, subtitle: subtitle, stats: stats)),
            SliverPadding(
              // Extra bottom space so the floating buttons don't cover the last card.
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
              sliver: SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: loading
                      ? (error == null ? const DashboardSkeleton() : ErrorBox(error!))
                      : Column(key: const ValueKey('content'), children: [
                          if (error != null) ...[ErrorBox(error!), const SizedBox(height: 16)],
                          for (final (index, child) in children.indexed) ...[
                            FadeSlideIn(delay: Duration(milliseconds: 90 * index), child: child),
                            const SizedBox(height: 16),
                          ],
                        ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle, required this.stats});

  final String title;
  final String? subtitle;
  final List<StatItem> stats;

  @override
  Widget build(BuildContext context) {
    final user = Auth.user;
    const white70 = TextStyle(color: Colors.white70, fontSize: 13);

    return GradientBackdrop(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (user != null) ...[
                // Tap your name for the profile sheet (fingerprint unlock, sign out).
                Expanded(
                  child: PressScale(
                    onTap: () => showProfileSheet(context),
                    child: Row(children: [
                      Avatar(name: user.fullName, background: Colors.white24, foreground: Colors.white),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(user.fullName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                          Text(humanize(user.role), style: white70),
                        ]),
                      ),
                      const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 20),
                    ]),
                  ),
                ),
              ] else
                const Spacer(),
              const NotificationBell(),
              IconButton(
                tooltip: 'Sign out',
                onPressed: () => signOut(context),
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
              ),
            ]),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FadeSlideIn(
                  child: Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: Text(subtitle!, style: white70.copyWith(fontSize: 14)),
                  ),
                ],
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  LayoutBuilder(builder: (context, constraints) {
                    final columns = constraints.maxWidth > 700 ? 4 : 2;
                    final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final (index, stat) in stats.indexed)
                        SizedBox(
                          width: width,
                          child: FadeSlideIn(
                            delay: Duration(milliseconds: 120 + 70 * index),
                            offset: const Offset(0, 0.25),
                            child: _StatTile(stat),
                          ),
                        ),
                    ]);
                  }),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.stat);

  final StatItem stat;

  @override
  Widget build(BuildContext context) {
    const valueStyle = TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700);
    final number = int.tryParse(stat.value);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: stat.color, borderRadius: BorderRadius.circular(10)),
          child: Icon(stat.icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Numbers count up (and count again when they change); text like "7 min" just shows.
            number != null ? CountUp(number, style: valueStyle) : Text(stat.value, style: valueStyle),
            Text(
              stat.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ]),
        ),
      ]),
    );
  }
}
