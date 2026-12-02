import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../services/auth.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'avatar.dart';
import 'notification_bell.dart';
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
/// a gradient header (user, bell, sign out, title, stats) and a list of sections.
/// Pull down to refresh.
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
      floatingActionButton: floatingActionButton,
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _Header(title: title, subtitle: subtitle, stats: stats)),
            if (loading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: error == null
                      ? const CircularProgressIndicator()
                      : Padding(padding: const EdgeInsets.all(24), child: ErrorBox(error!)),
                ),
              )
            else
              SliverPadding(
                // Extra bottom space so the floating buttons don't cover the last card.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
                sliver: SliverList.list(children: [
                  if (error != null) ...[ErrorBox(error!), const SizedBox(height: 16)],
                  for (final child in children) ...[child, const SizedBox(height: 16)],
                ]),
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

    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (user != null) ...[
                Avatar(name: user.fullName, background: Colors.white24, foreground: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      user.fullName,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    Text(humanize(user.role), style: white70),
                  ]),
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
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: white70.copyWith(fontSize: 14)),
                ],
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  LayoutBuilder(builder: (context, constraints) {
                    final columns = constraints.maxWidth > 700 ? 4 : 2;
                    final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [for (final stat in stats) SizedBox(width: width, child: _StatTile(stat))],
                    );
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
            Text(
              stat.value,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
            ),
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
