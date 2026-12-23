import 'package:flutter/material.dart';

/// Phone app bar titles (audit row 62): on a phone (< 600 px) the shell bar shares its width with the menu button,
/// the workspace switch and the bell, so long page titles were cut ("Portfolio Managem…"). On phones the title now
/// shrinks to fit (never cut), and the titles that would shrink below 85 % have a shorter phone version here.
/// Tablets and desktops keep the full title; the router's titles are unchanged.
const Map<String, String> _phoneTitles = {
  'Sales Report & Goals': 'Sales & Goals',
  'Bank & Cash Balance': 'Bank & Cash',
  'Cash Flow Statement': 'Cash Flow',
  'Departmental Review': 'Dept. Review',
  'Weekly Growth Score': 'Growth Score',
  'Orientation & Training': 'Orientation',
  'Expenses by Category': 'Expense Categories',
  'Operations Dashboard': 'Operations',
  'Client Re-engagement': 'Re-engagement',
  'Marketing Intelligence': 'Marketing Intel',
  'Services Management': 'Services',
  'Portfolio Management': 'Portfolio',
  'Quarterly Performance': 'Quarterly Results',
  'Receivables & Payables': 'AR & AP',
  'Administrative Expenses': 'Admin Expenses',
  'Convert Temporary Staff': 'Convert Temp Staff',
  'Marketing Weekly Report': 'Weekly Report',
  'Software & Subscriptions': 'Subscriptions',
  'Administrative Dashboard': 'Admin Dashboard',
  'Strategies & Developments': 'Strategies',
  'Marketing EOD & Team Log': 'EOD & Team Log',
  'Sales Returns / Credit Notes': 'Sales Returns',
  'HRA · House Rent Allowance': 'House Rent (HRA)',
};

/// The title the phone app bar shows for a page titled [title].
String phoneTitle(String title) => _phoneTitles[title] ?? title;

/// The phone shell bar's title: the phone version of [title], shrunk to fit if it must, never cut.
class PhoneAppBarTitle extends StatelessWidget {
  const PhoneAppBarTitle(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(phoneTitle(title)),
  );
}
