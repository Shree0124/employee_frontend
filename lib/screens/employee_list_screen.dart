import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/employee.dart';
import '../services/employee_api.dart';
import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';
import '../utils/date_format.dart';
import '../utils/employee_filter.dart';
import '../widgets/employee_widgets.dart';
import 'add_employee_screen.dart';
import 'employee_detail_screen.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key, required this.api});

  final EmployeeApi api;

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final _searchController = TextEditingController();

  EmployeeFilter _filter = EmployeeFilter.all;
  EmployeeList? _result;
  String? _error;
  bool _loading = true;
  int _requestId = 0;

  /// Set when the first load takes a while (sleeping free-tier server).
  bool _slow = false;
  Timer? _slowTimer;

  static const slowAfter = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_requestId; // ignore a stale response if refreshed twice
    setState(() {
      _loading = true;
      _error = null;
      _slow = false;
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(slowAfter, () {
      if (mounted && _loading && id == _requestId) setState(() => _slow = true);
    });
    try {
      final result = await widget.api.fetchEmployees();
      if (!mounted || id != _requestId) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } finally {
      if (id == _requestId) _slowTimer?.cancel();
    }
  }

  // Filtering is local: just rebuild, no network request.
  void _onSearchChanged(String _) => setState(() {});

  void _setFilter(EmployeeFilter f) {
    if (f != _filter) setState(() => _filter = f);
  }

  Future<void> _openDetail(Employee employee) async {
    var changed = false;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EmployeeDetailScreen(
          employee: employee,
          api: widget.api,
          onChanged: (_) => changed = true,
        ),
      ),
    );
    // Status changed: re-fetch so order, counts and badges come from the API.
    if (changed && mounted) await _load();
  }

  Future<void> _openAddEmployee() async {
    final departments = (_result?.employees ?? const <Employee>[])
        .map((e) => e.department)
        .toList();
    final created = await Navigator.of(context).push<Employee>(
      MaterialPageRoute(
        builder: (_) =>
            AddEmployeeScreen(api: widget.api, departments: departments),
      ),
    );
    if (created == null || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Added ${created.name}'),
          backgroundColor: AppColors.forest,
        ),
      );
    await _load(); // re-fetch so order, counts and highlight come from the API
  }

  @override
  Widget build(BuildContext context) {
    // No AppBar here, so set the status bar style for the green hero header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.cream,
        floatingActionButton: FloatingActionButton.extended(
          key: const ValueKey('add-employee-fab'),
          onPressed: _openAddEmployee,
          backgroundColor: AppColors.sage,
          foregroundColor: AppColors.cream,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text(
            'Add employee',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        // Responsive (SPEC.md §6.5): 1 column on phones, 2 on tablets, 3 on desktop.
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final size = Breakpoints.of(width);
            final pad = Breakpoints.pagePadding(width);
            final maxWidth = Breakpoints.contentMaxWidth(width);

            Widget constrained(Widget child) => Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            );

            return Column(
              children: [
                _Hero(
                  meta: _result?.meta,
                  loading: _loading,
                  onRefresh: _load,
                  padding: pad,
                  maxWidth: maxWidth,
                ),
                constrained(_buildToolbar(size, pad)),
                Expanded(
                  child: constrained(
                    _buildBody(Breakpoints.listColumns(width), pad),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Employee> get _all => _result?.employees ?? const <Employee>[];

  Widget _buildSearchField() => TextField(
    key: const ValueKey('search-field'),
    controller: _searchController,
    onChanged: _onSearchChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: 'Search name, role, department…',
      prefixIcon: const Icon(Icons.search_rounded),
      // Quick clear once something is typed.
      suffixIcon: _searchController.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
            ),
    ),
  );

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (f, label, icon) in const [
            (EmployeeFilter.all, 'All', Icons.groups_rounded),
            (EmployeeFilter.highlighted, '5+ yrs', Icons.star_rounded),
            (EmployeeFilter.active, 'Active', Icons.check_circle_rounded),
            (EmployeeFilter.inactive, 'Inactive', Icons.pause_circle_rounded),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FilterChip(
                filter: f,
                label: label,
                icon: icon,
                // Count respects the current search, so chips preview results.
                count: filterEmployees(
                  _all,
                  search: _searchController.text,
                  filter: f,
                ).length,
                selected: _filter == f,
                onSelected: () => _setFilter(f),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(ScreenSize size, double pad) {
    final shown = filterEmployees(
      _all,
      search: _searchController.text,
      filter: _filter,
    ).length;

    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 18, pad, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Desktop: search and filters share one row; smaller screens stack them.
          if (size == ScreenSize.expanded)
            Row(
              children: [
                Expanded(child: _buildSearchField()),
                const SizedBox(width: 16),
                _buildFilterChips(),
              ],
            )
          else ...[
            _buildSearchField(),
            const SizedBox(height: 12),
            _buildFilterChips(),
          ],
          const SizedBox(height: 12),
          if (_result != null)
            Row(
              children: [
                Text(
                  shown == _all.length
                      ? 'Showing all $shown'
                      : 'Showing $shown of ${_all.length}',
                  key: const ValueKey('results-count'),
                  style: TextStyle(
                    color: AppColors.forest.withValues(alpha: 0.7),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 16),
                if (size != ScreenSize.compact)
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: AppColors.sage,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '5+ yrs = active and more than 5 years with us',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.forest.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBody(int columns, double pad) {
    final gridPadding = EdgeInsets.fromLTRB(
      pad - 8,
      0,
      pad - 8,
      96,
    ); // FAB room

    if (_loading && _result == null) {
      // Skeleton cards in the same grid as the real ones.
      final grid = _Grid(
        count: columns * 3,
        columns: columns,
        padding: gridPadding,
        itemBuilder: (_) => const SkeletonCard(),
      );
      if (!_slow) return grid;
      return Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 4, pad, 8),
            child: _WakingUpBanner(),
          ),
          Expanded(child: grid),
        ],
      );
    }

    if (_error != null && _result == null) {
      return MessageView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load employees',
        message: _error,
        action: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      );
    }

    final employees = filterEmployees(
      _all,
      search: _searchController.text,
      filter: _filter,
    );

    return RefreshIndicator(
      color: AppColors.sage,
      onRefresh: _load,
      child: Stack(
        children: [
          if (employees.isEmpty)
            ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 32),
                MessageView(
                  icon: Icons.person_search_rounded,
                  title: 'No employees found',
                  message: 'Try a different search or filter.',
                  action:
                      _searchController.text.isEmpty &&
                          _filter == EmployeeFilter.all
                      ? null
                      : OutlinedButton(
                          onPressed: () {
                            _searchController.clear();
                            _setFilter(EmployeeFilter.all);
                            setState(() {});
                          },
                          child: const Text('Clear filters'),
                        ),
                ),
              ],
            )
          else
            _Grid(
              count: employees.length,
              columns: columns,
              padding: gridPadding,
              itemBuilder: (i) => EmployeeCard(
                employee: employees[i],
                margin: const EdgeInsets.all(8),
                onTap: () => _openDetail(employees[i]),
              ),
            ),
          if (_loading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                color: AppColors.sage,
                backgroundColor: AppColors.blush,
              ),
            ),
          if (_error != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 88, // above the FAB
              child: Material(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  leading: const Icon(
                    Icons.wifi_off_rounded,
                    color: AppColors.blush,
                  ),
                  title: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.cream),
                  ),
                  trailing: TextButton(
                    onPressed: _load,
                    child: const Text(
                      'Retry',
                      style: TextStyle(color: AppColors.blush),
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

/// Gradient page header: title, "as of" date, refresh, and summary stats.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.meta,
    required this.loading,
    required this.onRefresh,
    required this.padding,
    required this.maxWidth,
  });

  final EmployeeMeta? meta;
  final bool loading;
  final VoidCallback onRefresh;
  final double padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final m = meta;
    final cream80 = AppColors.cream.withValues(alpha: 0.8);

    return Container(
      key: const ValueKey('list-hero'),
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.forest, AppColors.sage],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsets.fromLTRB(padding, 14, padding, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      // Brand mark (assets/brand), cream tile on the gradient.
                      Container(
                        key: const ValueKey('app-logo'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/brand/logo-light.png',
                          width: 52,
                          height: 52,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: 'Employee Management logo',
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Employees',
                              style: TextStyle(
                                color: AppColors.cream,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                Text(
                                  'Team directory',
                                  style: TextStyle(
                                    color: cream80,
                                    fontSize: 13,
                                  ),
                                ),
                                if (m != null) ...[
                                  Text('·', style: TextStyle(color: cream80)),
                                  Text(
                                    'as of ${formatDisplayDate(m.asOf)}',
                                    style: TextStyle(
                                      color: cream80,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: AppColors.cream.withValues(alpha: 0.14),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Refresh',
                          color: AppColors.cream,
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: loading ? null : onRefresh,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _HeroStat(
                        key: const ValueKey('stat-total'),
                        icon: Icons.groups_rounded,
                        value: m?.total,
                        label: 'Total',
                      ),
                      const SizedBox(width: 10),
                      _HeroStat(
                        key: const ValueKey('stat-active'),
                        icon: Icons.check_circle_rounded,
                        value: m?.active,
                        label: 'Active',
                      ),
                      const SizedBox(width: 10),
                      _HeroStat(
                        key: const ValueKey('stat-highlighted'),
                        icon: Icons.star_rounded,
                        value: m?.highlighted,
                        label: '5+ yrs',
                        emphasised: true,
                      ),
                    ],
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

/// Translucent stat tile on the hero gradient.
class _HeroStat extends StatelessWidget {
  const _HeroStat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.emphasised = false,
  });

  final IconData icon;
  final int? value;
  final String label;

  /// The highlight stat gets a solid cream tile so it stands out.
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final fg = emphasised ? AppColors.sage : AppColors.cream;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: emphasised
              ? AppColors.cream
              : AppColors.cream.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.cream.withValues(alpha: emphasised ? 1 : 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value == null ? '–' : '$value',
              style: TextStyle(
                color: emphasised ? AppColors.forest : AppColors.cream,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: emphasised
                          ? AppColors.forest.withValues(alpha: 0.8)
                          : AppColors.cream.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Filter chip with an icon and a live result count.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.filter,
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  final EmployeeFilter filter;
  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.cream : AppColors.forest;
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onSelected(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      avatar: Icon(
        icon,
        size: 16,
        color: selected
            ? AppColors.cream
            : (filter == EmployeeFilter.highlighted
                  ? AppColors.sage
                  : AppColors.forest),
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: fg, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.cream.withValues(alpha: 0.2)
                  : AppColors.blush.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              key: ValueKey('chip-count-${filter.name}'),
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Items in [columns] per row. Items in a row share the height of the
/// tallest, so a card whose badges wrap never overflows or looks ragged.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.count,
    required this.columns,
    required this.padding,
    required this.itemBuilder,
  });

  final int count;
  final int columns;
  final EdgeInsetsGeometry padding;
  final Widget Function(int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final rowCount = (count / columns).ceil();

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: padding,
      itemCount: rowCount,
      itemBuilder: (context, row) {
        final start = row * columns;
        final cells = [
          for (var i = start; i < start + columns; i++)
            Expanded(
              child: i < count ? itemBuilder(i) : const SizedBox.shrink(),
            ),
        ];
        return columns == 1
            ? cells.single.child
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cells,
                ),
              );
      },
    );
  }
}

/// Shown when the first load is slow: the free backend may be waking up.
class _WakingUpBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('waking-up-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.sage,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Waking up the server… the first load can take up to a minute.',
              style: TextStyle(
                color: AppColors.forest,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
