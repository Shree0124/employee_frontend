import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';
import '../utils/date_format.dart';

/// Card colours (SPEC.md §6.2). Every card is white with a blush border;
/// the highlight is carried by the green "5+ yrs" badge.
class CardPalette {
  const CardPalette._();

  static const background = Colors.white;
  static const border = AppColors.blush;

  /// Black drop shadow under every card.
  static const shadow = Colors.black;
  static const elevation = 6.0;
  static final boxShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.28),
      blurRadius: 14,
      offset: const Offset(0, 5),
    ),
  ];
  static const foreground = AppColors.forest;
  static final muted = AppColors.forest.withValues(alpha: 0.75);
  static const avatarBg = AppColors.forest;
  static const avatarFg = AppColors.cream;
}

class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar({super.key, required this.employee, this.radius = 24});

  final Employee employee;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Inactive employees are visibly muted.
    final bg = employee.isActive
        ? CardPalette.avatarBg
        : AppColors.forest.withValues(alpha: 0.38);
    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: Text(
        employee.initials,
        style: TextStyle(
          color: CardPalette.avatarFg,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.66,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Small pill. The 5+ yrs badge carries the highlight meaning in text and icon,
/// not only colour.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.icon,
    this.borderColor,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          // Shrinks with an ellipsis instead of overflowing a narrow card.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Status badges. [onDark] is for the dark gradient header on the detail
/// screen: the green 5+ yrs badge gets a cream outline so it stays readable.
List<Widget> employeeBadges(Employee e, {bool onDark = false}) => [
  if (e.isHighlighted)
    Pill(
      key: const ValueKey('veteran-badge'),
      label: '5+ yrs',
      icon: Icons.star_rounded,
      bg: AppColors.sage,
      fg: AppColors.cream,
      borderColor: onDark ? AppColors.cream : null,
    ),
  Pill(
    label: e.isActive ? 'Active' : 'Inactive',
    icon: e.isActive ? Icons.check_circle_rounded : Icons.pause_circle_rounded,
    bg: onDark
        ? AppColors.cream.withValues(alpha: 0.18)
        : (e.isActive ? AppColors.forest : AppColors.cream),
    fg: onDark || e.isActive ? AppColors.cream : CardPalette.muted,
  ),
];

/// White rounded container with the blush border and black drop shadow
/// shared by the detail and add screens.
class ShadowCard extends StatelessWidget {
  const ShadowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  static final _radius = BorderRadius.circular(20);

  @override
  Widget build(BuildContext context) {
    // Shadow on the outside, a real Material surface inside, so ink
    // ripples from ListTiles / InkWells in the card stay visible.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: CardPalette.boxShadow,
      ),
      child: Material(
        color: CardPalette.background,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: _radius,
          side: const BorderSide(color: CardPalette.border),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Small rounded square holding an icon, used in info rows and stat tiles.
class IconChip extends StatelessWidget {
  const IconChip(this.icon, {super.key, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: AppColors.sage, size: size * 0.55),
    );
  }
}

/// Uppercase section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.topPadding = 20});

  final String text;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, topPadding, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: AppColors.forest.withValues(alpha: 0.65),
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class EmployeeCard extends StatefulWidget {
  const EmployeeCard({
    super.key,
    required this.employee,
    this.onTap,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final Employee employee;
  final VoidCallback? onTap;

  /// Outer spacing; the list grid passes a uniform margin.
  final EdgeInsetsGeometry margin;

  @override
  State<EmployeeCard> createState() => _EmployeeCardState();
}

class _EmployeeCardState extends State<EmployeeCard> {
  bool _hover = false; // mouse / web: lift the card on hover

  @override
  Widget build(BuildContext context) {
    final e = widget.employee;
    final years = e.yearsOfService;
    final nameColor = e.isActive ? CardPalette.foreground : CardPalette.muted;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        child: Card(
          key: ValueKey('employee-card-${e.id}'),
          color: CardPalette.background,
          elevation: _hover ? CardPalette.elevation + 4 : CardPalette.elevation,
          shadowColor: CardPalette.shadow,
          surfaceTintColor:
              Colors.transparent, // keep white, no Material 3 tint
          margin: widget.margin,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: _hover ? AppColors.sage : CardPalette.border,
              width: _hover ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
              child: Row(
                children: [
                  Hero(
                    tag: 'avatar-${e.id}',
                    child: EmployeeAvatar(employee: e, radius: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.name,
                          style: TextStyle(
                            color: nameColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${e.designation} · ${e.department}',
                          style: TextStyle(
                            color: CardPalette.muted,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.event_rounded,
                              size: 13,
                              color: AppColors.forest.withValues(alpha: 0.5),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Joined ${formatDisplayDate(e.joiningDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.forest.withValues(
                                    alpha: 0.6,
                                  ),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: employeeBadges(e),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$years',
                        style: TextStyle(
                          color: nameColor,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        years == 1 ? 'year' : 'years',
                        style: TextStyle(
                          color: CardPalette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  AnimatedSlide(
                    duration: const Duration(milliseconds: 160),
                    offset: Offset(_hover ? 0.15 : 0, 0),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: _hover
                          ? AppColors.sage
                          : AppColors.forest.withValues(alpha: 0.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder card shown while the list loads (pulsing skeleton).
class SkeletonCard extends StatefulWidget {
  const SkeletonCard({super.key, this.margin = const EdgeInsets.all(8)});

  final EdgeInsetsGeometry margin;

  @override
  State<SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<SkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _bar(double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.blush.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.margin,
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
        child: ShadowCard(
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.blush.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(140, 14),
                    const SizedBox(height: 8),
                    _bar(190, 10),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _bar(64, 20),
                        const SizedBox(width: 6),
                        _bar(64, 20),
                      ],
                    ),
                  ],
                ),
              ),
              _bar(28, 28),
            ],
          ),
        ),
      ),
    );
  }
}

class SummaryTile extends StatelessWidget {
  const SummaryTile({
    super.key,
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final String label;
  final int value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: TextStyle(
                color: fg,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: fg.withValues(alpha: 0.85), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.blush.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 46, color: AppColors.sage),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Desktop web (≥ 1024px): no back arrow; a breadcrumb leads back instead
/// (SPEC.md §6.5). Phones and tablets keep the arrow.
bool isDesktopWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.expanded;

/// "Employees › [current]". Clicking "Employees" returns to the list.
class Breadcrumb extends StatefulWidget {
  const Breadcrumb({super.key, required this.current});

  final String current;

  @override
  State<Breadcrumb> createState() => _BreadcrumbState();
}

class _BreadcrumbState extends State<Breadcrumb> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.cream.withValues(alpha: 0.75);
    return Row(
      key: const ValueKey('breadcrumb'),
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: Semantics(
            button: true,
            label: 'Back to employees',
            child: GestureDetector(
              key: const ValueKey('breadcrumb-employees'),
              onTap: () => Navigator.of(context).maybePop(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cream.withValues(
                    alpha: _hover ? 0.16 : 0.08,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.groups_rounded,
                      size: 16,
                      color: AppColors.cream,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Employees',
                      style: TextStyle(
                        color: AppColors.cream,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: _hover ? TextDecoration.underline : null,
                        decorationColor: AppColors.cream,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.chevron_right_rounded, size: 18, color: muted),
        ),
        Flexible(
          child: Text(
            widget.current,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
