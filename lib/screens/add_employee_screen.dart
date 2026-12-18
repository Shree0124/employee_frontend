import 'package:flutter/material.dart';

import '../models/employee.dart';
import '../services/employee_api.dart';
import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';
import '../utils/date_format.dart';
import '../widgets/employee_widgets.dart';

/// Add employee form (SPEC.md §6.2 #3). Pops with the created [Employee].
class AddEmployeeScreen extends StatefulWidget {
  const AddEmployeeScreen({
    super.key,
    required this.api,
    this.departments = const [],
  });

  final EmployeeApi api;

  /// Existing departments, offered as autocomplete suggestions.
  final List<String> departments;

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _designation = TextEditingController();
  final _joiningDateText = TextEditingController();
  TextEditingController? _department; // owned by Autocomplete

  DateTime? _joiningDate;
  bool _isActive = true;
  bool _saving = false;

  /// Field errors returned by the API (422), shown under the matching field.
  Map<String, String> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {})); // live avatar initials
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _designation.dispose();
    _joiningDateText.dispose();
    super.dispose();
  }

  String get _initials {
    final parts = _name.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return initials.isEmpty ? '?' : initials;
  }

  void _clearServerError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() => _serverErrors = Map.of(_serverErrors)..remove(field));
    }
  }

  String? _required(String? v, String label) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return '$label is required';
    if (value.length < 2) return '$label must be at least 2 characters';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _joiningDate ?? today,
      firstDate: DateTime(1970),
      lastDate: today, // no future joining dates
      helpText: 'Joining date',
    );
    if (picked != null) {
      setState(() {
        _joiningDate = picked;
        _joiningDateText.text = formatDisplayDate(picked);
      });
      _clearServerError('joining_date');
      _formKey.currentState?.validate();
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final created = await widget.api.createEmployee(
        EmployeeDraft(
          name: _name.text,
          email: _email.text,
          designation: _designation.text,
          department: _department?.text ?? '',
          joiningDate: _joiningDate!,
          isActive: _isActive,
        ),
      );
      if (mounted) Navigator.of(context).pop(created);
    } on ApiValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _serverErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors.isEmpty) _showError(e.message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showError(e.message);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.forest),
      );
  }

  InputDecoration _decoration(
    String label,
    IconData icon,
    String field, {
    String? hint,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: Icon(icon),
    errorText: _serverErrors[field],
    errorMaxLines: 2,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Desktop: breadcrumb instead of a back arrow (SPEC.md §6.5).
        automaticallyImplyLeading: !isDesktopWidth(context),
        title: isDesktopWidth(context)
            ? const Breadcrumb(current: 'Add employee')
            : const Text(
                'Add employee',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
      ),
      // One card, one column of fields (SPEC.md §6.2 #3), centred at a
      // readable width on every screen size.
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final wide = Breakpoints.twoPane(width);
          final pad = Breakpoints.pagePadding(width);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(pad, 20, pad, 24),
                  children: [
                    ShadowCard(
                      key: const ValueKey('add-form-card'),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildIntro(),
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: AppColors.blush.withValues(alpha: 0.8),
                          ),
                          const SizedBox(height: 18),
                          const _FormSection(
                            icon: Icons.badge_outlined,
                            title: 'Personal details',
                          ),
                          TextFormField(
                            key: const ValueKey('field-name'),
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: _decoration(
                              'Full name',
                              Icons.person_outline_rounded,
                              'name',
                            ),
                            validator: (v) => _required(v, 'Name'),
                            onChanged: (_) => _clearServerError('name'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const ValueKey('field-email'),
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: _decoration(
                              'Email',
                              Icons.mail_outline_rounded,
                              'email',
                              hint: 'name@company.com',
                            ),
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (value.isEmpty) return 'Email is required';
                              if (!_emailPattern.hasMatch(value)) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                            onChanged: (_) => _clearServerError('email'),
                          ),
                          const SizedBox(height: 24),
                          const _FormSection(
                            icon: Icons.work_outline_rounded,
                            title: 'Role & status',
                          ),
                          TextFormField(
                            key: const ValueKey('field-designation'),
                            controller: _designation,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: _decoration(
                              'Designation',
                              Icons.work_outline_rounded,
                              'designation',
                            ),
                            validator: (v) => _required(v, 'Designation'),
                            onChanged: (_) => _clearServerError('designation'),
                          ),
                          const SizedBox(height: 14),
                          _buildDepartmentField(),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const ValueKey('field-joining-date'),
                            controller: _joiningDateText,
                            readOnly: true,
                            onTap: _pickDate,
                            decoration:
                                _decoration(
                                  'Joining date',
                                  Icons.event_rounded,
                                  'joining_date',
                                  hint: 'Select a date',
                                ).copyWith(
                                  suffixIcon: const Icon(
                                    Icons.expand_more_rounded,
                                  ),
                                ),
                            validator: (_) => _joiningDate == null
                                ? 'Joining date is required'
                                : null,
                          ),
                          const SizedBox(height: 6),
                          SwitchListTile(
                            key: const ValueKey('field-active'),
                            contentPadding: const EdgeInsets.only(left: 4),
                            value: _isActive,
                            activeThumbColor: AppColors.cream,
                            activeTrackColor: AppColors.sage,
                            onChanged: (v) => setState(() => _isActive = v),
                            title: const Text(
                              'Active employee',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              _isActive
                                  ? 'Currently working here'
                                  : 'No longer active',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Wide screens: Save sits right under the card, same width.
                    if (wide) ...[
                      const SizedBox(height: 20),
                      _buildSaveButton(),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
      // Phones and narrow windows: Save stays pinned to the bottom, within thumb reach.
      bottomNavigationBar: Breakpoints.twoPane(MediaQuery.sizeOf(context).width)
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 608),
                  child: _buildSaveButton(),
                ),
              ),
            ),
    );
  }

  Widget _buildSaveButton() => SizedBox(
    height: 52,
    width: double.infinity,
    child: FilledButton.icon(
      key: const ValueKey('save-employee'),
      onPressed: _saving ? null : _save,
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        disabledBackgroundColor: AppColors.sage.withValues(alpha: 0.6),
        disabledForegroundColor: AppColors.cream,
      ),
      icon: _saving
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.cream,
              ),
            )
          : const Icon(Icons.check_rounded),
      label: Text(
        _saving ? 'Saving…' : 'Save employee',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );

  Widget _buildIntro() {
    return Row(
      key: const ValueKey('add-intro'),

      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.forest,
          child: Text(
            _initials,
            style: const TextStyle(
              color: AppColors.cream,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _name.text.trim().isEmpty
                    ? 'New team member'
                    : _name.text.trim(),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Active employees with more than 5 years get the green 5+ yrs badge.',
                style: TextStyle(
                  color: AppColors.forest.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDepartmentField() {
    final options = widget.departments.toSet().toList()..sort();

    return Autocomplete<String>(
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        return q.isEmpty
            ? options
            : options.where((d) => d.toLowerCase().contains(q));
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        _department = controller;
        return TextFormField(
          key: const ValueKey('field-department'),
          controller: controller,
          focusNode: focusNode,
          textCapitalization: TextCapitalization.words,
          decoration: _decoration(
            'Department',
            Icons.apartment_rounded,
            'department',
            hint: 'e.g. Engineering',
          ),
          validator: (v) => _required(v, 'Department'),
          onChanged: (_) => _clearServerError('department'),
          onFieldSubmitted: (_) => onSubmitted(),
        );
      },
      optionsViewBuilder: (context, onSelected, opts) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 6,
          shadowColor: Colors.black,
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              shrinkWrap: true,
              children: [
                for (final o in opts)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.apartment_rounded,
                      color: AppColors.sage,
                      size: 20,
                    ),
                    title: Text(o),
                    onTap: () => onSelected(o),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small heading that groups fields inside the single form card.
class _FormSection extends StatelessWidget {
  const _FormSection({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.blush.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: AppColors.forest),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.forest.withValues(alpha: 0.75),
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
