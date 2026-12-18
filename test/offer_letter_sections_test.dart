// Offer letter with numbered headings + bullets and a chosen probation
// (2026-12-16). Set OFFER_PDF_OUT to a folder to also save the PDFs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

Offer _offer({int probation = 2, double after = 18000}) => Offer(
      id: 'o1',
      candidateName: 'Jumana Sherin',
      designation: 'Digital Marketing Executive',
      department: 'Marketing',
      salary: 15000,
      basicSalary: 15000,
      reportingTo: 'Marketing Manager',
      probationMonths: probation,
      salaryAfterProbation: after,
      joiningDate: DateTime(2026, 12, 18),
      responsibilities: const [
        'Campaign Management',
        '- Plan and run paid campaigns on Meta (Instagram/Facebook) and Google Ads to generate bookings and enquiries.',
        '- Manage campaign budgets, targeting, ad creatives, and A/B testing.',
        '- Run city-specific and seasonal campaigns (wedding season, festive offers) in line with Pan India expansion goals.',
        'Content Creation',
        '- Conceptualize and create reels, posts, stories, carousels, and short-form video content.',
        '- Prepare captions, scripts, hashtags, and creative briefs aligned with brand voice.',
        'Social Media Management',
        '- Coordinate with the Social Media Manager on the monthly content calendar.',
        '- Monitor engagement, respond to comments and messages.',
      ],
    );

Future<void> _save(String name, List<int> bytes) async {
  final dir = Platform.environment['OFFER_PDF_OUT'];
  if (dir == null || dir.isEmpty) return;
  await File('$dir/$name').writeAsBytes(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('2 months probation + salary after probation + sections', () async {
    final bytes = await generateOfferLetterPdf(offer: _offer(), issueDate: DateTime(2026, 11, 15));
    expect(bytes.length, greaterThan(1000));
    await _save('offer_2_months.pdf', bytes);
  });

  test('no probation', () async {
    final bytes = await generateOfferLetterPdf(offer: _offer(probation: 0), issueDate: DateTime(2026, 11, 15));
    expect(bytes.length, greaterThan(1000));
    await _save('offer_no_probation.pdf', bytes);
  });
}
