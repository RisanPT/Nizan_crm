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

  // ── Headings + bullets, probation (2026-12-16) ──────────────────────────
  test('headings with bullets are grouped; numbering on headings dropped', () {
    final s = responsibilitySections([
      '1.Campaign Management',
      '- Plan and run paid campaigns',
      '● Manage campaign budgets',
      'Content Creation',
      '- Create reels',
    ]);
    expect(s.map((x) => x.title).toList(), ['Campaign Management', 'Content Creation']);
    expect(s[0].bullets, ['Plan and run paid campaigns', 'Manage campaign budgets']);
    expect(s[1].bullets, ['Create reels']);
  });

  test('an old flat list stays one heading per line with no bullets', () {
    final s = responsibilitySections(['Strategic Planning - Develop goals', 'Core Role Execution - Deliver']);
    expect(s.length, 2);
    expect(s.every((x) => x.bullets.isEmpty), isTrue);
  });

  test('a JD written as headings + bullets keeps its structure', () {
    const jd = 'Key Responsibilities:\n'
        '1.Campaign Management\n'
        '● Plan and run paid campaigns on Meta\n'
        '● Manage campaign budgets\n'
        'Content Creation:\n'
        '• Create reels and posts\n'
        '• Prepare captions\n'
        'Requirements:\n'
        'Degree in marketing\n';
    expect(responsibilitiesFromJd(jd), [
      'Campaign Management',
      '- Plan and run paid campaigns on Meta',
      '- Manage campaign budgets',
      'Content Creation',
      '- Create reels and posts',
      '- Prepare captions',
    ]);
  });

  test('probation wording', () {
    expect(probationMonthsWords(2), 'TWO (2) months');
    expect(probationMonthsWords(1), 'ONE (1) month');
    expect(probationMonthsWords(6), 'SIX (6) months');
  });

  test('offer JSON: 0 probation kept, missing → 3, salary after probation read', () {
    expect(Offer.fromJson({'_id': 'o', 'probationMonths': 0}).probationMonths, 0);
    expect(Offer.fromJson({'_id': 'o'}).probationMonths, 3);
    expect(Offer.fromJson({'_id': 'o', 'probationMonths': 2, 'salaryAfterProbation': 18000}).salaryAfterProbation, 18000);
  });
}
