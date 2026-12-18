import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/employee.dart';
import '../services/employee_api.dart';
import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';
import '../utils/date_format.dart';
import '../widgets/employee_widgets.dart';

/// Profile-style detail screen (SPEC.md §6.2 #2): collapsing gradient header,
/// recognition banner, stat tiles, status switch and grouped info cards.
class EmployeeDetailScreen extends StatefulWidget {
  const EmployeeDetailScreen({
    super.key,
    required this.employee,
    required this.api,
    this.onChanged,
  });

  final Employee employee;
  final EmployeeApi api;

  /// Called with the updated employee after a successful status change,
  /// so the list knows to refresh.
  final ValueChanged<Employee>? onChanged;

  /// Header height below the status bar. Grows with the system text size so
  /// the name, title and badges always fit.
  static double _expandedHeight(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    // Wide screens use a compact horizontal header (avatar beside the name).
    if (Breakpoints.twoPane(MediaQuery.sizeOf(context).width)) {
      return 150 + 60 * textScale.clamp(1.0, 2.0);
    }
    return 236 + 84 * textScale.clamp(1.0, 2.0);
  }

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen> {
  late Employee _employee = widget.employee;
  bool _savingStatus = false;

  String get _firstName => _employee.name.trim().split(RegExp(r'\s+')).first;

  /// SPEC.md §6.2 #2 status card: confirm before deactivating, PATCH, then
  /// update the whole screen from the API response.
  Future<void> _setStatus(bool isActive) async {
    if (_savingStatus || isActive == _employee.isActive) return;

    if (!isActive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) =>
            _DeactivateDialog(employee: _employee, firstName: _firstName),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _savingStatus = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await widget.api.updateStatus(
        _employee.id,
        isActive: isActive,
      );
      if (!mounted) return;
      setState(() {
        _employee = updated;
        _savingStatus = false;
      });
      widget.onChanged?.call(updated);
      _snack(
        messenger,
        isActive
            ? '$_firstName is now active'
            : '$_firstName marked as inactive',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _savingStatus = false);
      _snack(messenger, 'Could not update status: ${e.message}');
    }
  }

  void _snack(ScaffoldMessengerState messenger, String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), backgroundColor: AppColors.forest),
    );

  @override
  Widget build(BuildContext context) {
    final e = _employee;
    final expandedHeight = EmployeeDetailScreen._expandedHeight(context);
    final desktop = isDesktopWidth(context);

    // Esc goes back on desktop, where there is no back arrow.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppColors.cream,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: !desktop,
                expandedHeight: expandedHeight,
                backgroundColor: AppColors.forest,
                foregroundColor: AppColors.cream,
                flexibleSpace: LayoutBuilder(
                  builder: (context, constraints) {
                    final topInset = MediaQuery.paddingOf(context).top;
                    final collapsedHeight = kToolbarHeight + topInset;
                    // 1.0 = fully expanded, 0.0 = collapsed to the toolbar.
                    final fullHeight = expandedHeight + topInset;
                    final t =
                        ((constraints.maxHeight - collapsedHeight) /
                                (fullHeight - collapsedHeight))
                            .clamp(0.0, 1.0);

                    return Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.hardEdge,
                      children: [
                        // Always laid out at full size and anchored to the bottom,
                        // so collapsing slides it up under the toolbar instead of
                        // squeezing (and overflowing) its contents.
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: fullHeight,
                          child: Opacity(
                            opacity: t,
                            child: _Header(
                              employee: e,
                              wide: Breakpoints.twoPane(constraints.maxWidth),
                            ),
                          ),
                        ),
                        // Desktop: breadcrumb in the toolbar row, aligned with the content.
                        if (desktop)
                          Positioned(
                            top: topInset,
                            left: 0,
                            right: 0,
                            height: kToolbarHeight,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1200 - 48,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Breadcrumb(current: e.name),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // Name fades into the toolbar as the header collapses
                        // (desktop already shows it in the breadcrumb).
                        if (!desktop)
                          Positioned(
                            left: 56,
                            right: 16,
                            bottom: 0,
                            height: kToolbarHeight,
                            child: Opacity(
                              opacity: (1 - t * 2.5).clamp(0.0, 1.0),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  e.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.cream,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                // Responsive (SPEC.md §6.5): one column on phones; two columns on
                // wide screens (overview | contact + employment).
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final twoPane = Breakpoints.twoPane(width);
                    final pad = Breakpoints.pagePadding(width);

                    final overview = <Widget>[
                      // Two columns: a label here mirrors "Contact" on the right,
                      // so the first cards of both columns line up.
                      if (twoPane)
                        const SectionLabel('Overview', topPadding: 0),
                      if (e.isHighlighted) ...[
                        _RecognitionBanner(),
                        const SizedBox(height: 16),
                      ],
                      _StatsRow(employee: e),
                      const SectionLabel('Status'),
                      _StatusCard(
                        employee: e,
                        saving: _savingStatus,
                        onChanged: _setStatus,
                      ),
                    ];
                    final details = <Widget>[
                      SectionLabel('Contact', topPadding: twoPane ? 0 : 20),
                      ShadowCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: _InfoRow(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email',
                          value: e.email,
                          trailing: const Icon(
                            Icons.copy_rounded,
                            size: 18,
                            color: AppColors.sage,
                          ),
                          onTap: () => _copyEmail(context),
                        ),
                      ),
                      const SectionLabel('Employment'),
                      ShadowCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            _InfoRow(
                              icon: Icons.badge_outlined,
                              label: 'Employee ID',
                              value: e.id,
                            ),
                            const _RowDivider(),
                            _InfoRow(
                              icon: Icons.work_outline_rounded,
                              label: 'Designation',
                              value: e.designation,
                            ),
                            const _RowDivider(),
                            _InfoRow(
                              icon: Icons.apartment_rounded,
                              label: 'Department',
                              value: e.department,
                            ),
                          ],
                        ),
                      ),
                    ];

                    Widget column(List<Widget> children) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    );

                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: twoPane ? 1200 : 760,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(pad, 20, pad, 32),
                          child: twoPane
                              ? Row(
                                  key: const ValueKey('detail-two-pane'),
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 6, child: column(overview)),
                                    const SizedBox(width: 24),
                                    Expanded(flex: 5, child: column(details)),
                                  ],
                                )
                              : column([...overview, ...details]),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyEmail(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _employee.email));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Email copied')));
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.employee,
    required this.saving,
    required this.onChanged,
  });

  final Employee employee;
  final bool saving;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = employee.isActive;

    return ShadowCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          IconChip(active ? Icons.toggle_on_rounded : Icons.toggle_off_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Active employee',
                  style: TextStyle(
                    color: AppColors.forest,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active
                      ? 'Currently working here'
                      : 'Marked as inactive · not highlighted',
                  key: const ValueKey('status-subtitle'),
                  style: TextStyle(
                    color: AppColors.forest.withValues(alpha: 0.65),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 60,
            height: 40,
            child: Center(
              child: saving
                  ? const SizedBox(
                      key: ValueKey('status-saving'),
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.sage,
                      ),
                    )
                  : Switch(
                      key: const ValueKey('status-switch'),
                      value: active,
                      activeThumbColor: AppColors.cream,
                      activeTrackColor: AppColors.sage,
                      inactiveThumbColor: AppColors.forest,
                      inactiveTrackColor: AppColors.blush.withValues(
                        alpha: 0.6,
                      ),
                      onChanged: onChanged,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeactivateDialog extends StatelessWidget {
  const _DeactivateDialog({required this.employee, required this.firstName});

  final Employee employee;
  final String firstName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: const Icon(
        Icons.pause_circle_rounded,
        color: AppColors.forest,
        size: 40,
      ),
      title: Text(
        'Mark $firstName as inactive?',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.forest,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Text(
        employee.isHighlighted
            ? 'They will lose the green 5+ yrs highlight. You can make them active again at any time.'
            : 'You can make them active again at any time.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.forest),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.forest),
          ),
        ),
        FilledButton(
          key: const ValueKey('confirm-deactivate'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Mark inactive'),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.employee, this.wide = false});

  final Employee employee;

  /// Horizontal layout for desktop widths, aligned with the body content.
  final bool wide;

  Widget _wideContent(Employee e) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          color: AppColors.cream,
          shape: BoxShape.circle,
        ),
        child: Hero(
          tag: 'avatar-${e.id}',
          child: EmployeeAvatar(employee: e, radius: 44),
        ),
      ),
      const SizedBox(width: 22),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.cream,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${e.designation} · ${e.department}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.cream.withValues(alpha: 0.85),
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: employeeBadges(e, onDark: true),
            ),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final e = employee;
    final top = MediaQuery.paddingOf(context).top;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: AppColors.cream,
            shape: BoxShape.circle,
          ),
          child: Hero(
            tag: 'avatar-${e.id}',
            child: EmployeeAvatar(employee: e, radius: 42),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          e.name,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.cream,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${e.designation} · ${e.department}',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.cream.withValues(alpha: 0.85),
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: employeeBadges(e, onDark: true),
        ),
      ],
    );

    if (wide) {
      return Container(
        key: const ValueKey('detail-header'),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.forest, AppColors.sage],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(right: -40, top: -60, child: _Bubble(size: 240)),
            const Positioned(
              right: 160,
              bottom: -90,
              child: _Bubble(size: 160),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  32,
                  top + kToolbarHeight - 12,
                  32,
                  20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    // Same max width as the two-pane body below.
                    constraints: const BoxConstraints(maxWidth: 1200 - 48),
                    child: _wideContent(e),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('detail-header'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.forest, AppColors.sage],
        ),
      ),
      child: Stack(
        children: [
          // Soft decorative circles.
          const Positioned(right: -60, top: -40, child: _Bubble(size: 200)),
          const Positioned(left: -50, bottom: -70, child: _Bubble(size: 170)),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                top + kToolbarHeight - 8,
                24,
                20,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) => Center(
                  // Safety net for extreme text sizes: shrink rather than overflow.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                      ),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.cream.withValues(alpha: 0.07),
    ),
  );
}

class _RecognitionBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ShadowCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.sage,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: AppColors.cream,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Long-serving team member',
                  style: TextStyle(
                    color: AppColors.sage,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Active and more than 5 years with the organization',
                  style: TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final e = employee;
    final years = e.yearsOfService;

    // Equal-height tiles even when one label wraps.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatTile(
            icon: Icons.timelapse_rounded,
            value: '$years',
            label: years == 1 ? 'Year of service' : 'Years of service',
          ),
          const SizedBox(width: 12),
          _StatTile(
            icon: Icons.event_rounded,
            value: formatDisplayDate(e.joiningDate),
            label: 'Joined',
          ),
          const SizedBox(width: 12),
          _StatTile(
            icon: e.isActive
                ? Icons.check_circle_rounded
                : Icons.pause_circle_rounded,
            value: e.isActive ? 'Active' : 'Inactive',
            label: 'Status',
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ShadowCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconChip(icon, size: 34),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  color: AppColors.forest,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: AppColors.forest.withValues(alpha: 0.65),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            IconChip(icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: AppColors.forest.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: AppColors.forest,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 70,
    endIndent: 16,
    color: AppColors.blush.withValues(alpha: 0.7),
  );
}
