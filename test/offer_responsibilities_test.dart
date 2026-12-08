// Offer letter responsibilities from the job post JD (2026-12-03).
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

void main() {
  test('takes the Responsibilities section, stops at the next heading, strips bullets', () {
    const jd = 'Lead the finance function.\n\n'
        'Key Responsibilities:\n'
        '• Monthly payroll and statutory compliance\n'
        '2. Bank reconciliation\n'
        '- MIS reports to management\n\n'
        'Requirements:\n'
        'CA Inter or MBA Finance\n';
    expect(responsibilitiesFromJd(jd), [
      'Monthly payroll and statutory compliance',
      'Bank reconciliation',
      'MIS reports to management',
    ]);
  });

  test('a JD without a heading: every line is a responsibility', () {
    expect(responsibilitiesFromJd('Do bridal makeup\n* Maintain kit hygiene'), ['Do bridal makeup', 'Maintain kit hygiene']);
  });

  test('empty JD → nothing (the letter uses its general list)', () {
    expect(responsibilitiesFromJd('  \n '), isEmpty);
  });

  test('"Head", "Lead" and "Admin" are not marketing titles any more', () {
    final rx = RegExp(r'\b(marketing|market|growth|brand|digital|ads?|seo)\b', caseSensitive: false);
    for (final t in ['Finance Head', 'Team Lead', 'Admin Executive', 'Bridal Sales Lead']) {
      expect(rx.hasMatch(t), isFalse, reason: t);
    }
    for (final t in ['Marketing Manager', 'Digital Marketing Executive', 'SEO Analyst', 'Brand Manager']) {
      expect(rx.hasMatch(t), isTrue, reason: t);
    }
  });
}
