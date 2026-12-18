/// Single display format for every date in the UI (SPEC.md §6.4): `17 Dec 2026`.
/// The API keeps ISO `YYYY-MM-DD`; this is only for what users read.
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatDisplayDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';
