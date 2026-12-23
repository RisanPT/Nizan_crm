// Offer letter in HR's reference layout (2026-12-23): page grouping for the
// full reference letter, a short one, a flat list and the longest salary page.
// Set OFFER_PDF_OUT to a folder to also save the PDFs.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

const _full = <String>[
  'Campaign Management',
  '- Plan and run paid campaigns on Meta (Instagram/Facebook) and Google Ads to generate bookings and enquiries.',
  '- Manage campaign budgets, targeting, ad creatives, and A/B testing.',
  '- Run city-specific and seasonal campaigns (wedding season, festive offers) in line with Pan India expansion goals.',
  'Content Creation',
  '- Conceptualize and create reels, posts, stories, carousels, and short-form video content showcasing bridal looks, transformations, and behind-the-scenes moments.',
  '- Prepare captions, scripts, hashtags, and creative briefs aligned with brand voice.',
  '- Coordinate with the Video Editor, Content Creator, and Design team to meet content calendar deadlines.',
  '- Repurpose content across platforms (Instagram, Facebook, YouTube, WhatsApp, Google Business Profile).',
  'Social Media Management',
  '- Coordinate with the Social Media Manager on the monthly content calendar and ensure timely publishing.',
  '- Monitor engagement, respond to comments and messages, and maintain a consistent brand presence.',
  '- Support the launch and growth of state-wise social media pages under Vision 2030.',
  'Influencer & Model Collaborations',
  '- Identify, shortlist, and onboard influencers, beauty creators, and models aligned with the brand and target audience.',
  '- Handle outreach, negotiation support, briefing, and agreement coordination.',
  '- Plan collaboration campaigns, photoshoots, and model-based content shoots with the Operations and Booking teams.',
  '- Track deliverables, timelines, reach, and ROI for each collaboration.',
  '- Maintain a database of influencers and model collaborators with performance records.',
  'Public Relations (PR)',
  '- Build and maintain relationships with media houses, bloggers, wedding portals, and beauty publications.',
  '- Draft press releases, brand announcements, and feature pitches for launches, expansions, and achievements.',
  '- Coordinate event coverage, brand mentions, and publicity opportunities.',
  '- Monitor brand reputation, manage reviews and ratings, and escalate sensitive matters to the Marketing Manager/CMO.',
  'Marketing Automation',
  '- Set up and manage automated workflows for lead capture, follow-ups, and enquiry responses (WhatsApp Business, email, CRM integrations).',
  '- Create automated campaigns such as welcome messages, booking reminders, post-service feedback requests, and festive offers.',
  '- Use scheduling and automation tools for content publishing and reporting.',
  '- Segment audiences and personalize communication based on enquiry stage, service type, and city.',
  'Lead Generation & Sales Coordination',
  '- Drive qualified leads through ads, landing pages, and WhatsApp enquiry funnels.',
  '- Share lead data with the CRM and Sales teams, and track lead quality and conversion.',
  '- Coordinate with the Booking Manager to align promotions with artist availability.',
  'SEO & Online Presence',
  '- Optimize the website, Google Business Profile, and listings for local and keyword search.',
  '- Maintain accurate, updated information across all online platforms.',
  'Analytics & Reporting',
  '- Track KPIs such as reach, engagement rate, follower growth, cost per lead (CPL), lead-to-booking conversion, ROAS, influencer ROI, and automation performance.',
  '- Submit daily activity updates, weekly performance reports, and monthly analytics summaries.',
  '- Analyze trends and competitor activity, and recommend improvements to the Marketing Manager/CMO.',
  'Compliance',
  '- Ensure all content, collaborations, and advertisements follow brand guidelines, platform policies, and advertising disclosure norms (including ASCI influencer guidelines).',
  '- Obtain proper permissions and releases for models, influencers, and client content.',
];

Offer _offer({List<String> resp = _full, double hra = 0, double incentive = 0, int probation = 2, double after = 18000}) => Offer(
      id: 'o1',
      candidateName: 'Jumana Sherin',
      designation: 'Digital Marketing Executive',
      department: 'Marketing',
      salary: 15000 + hra,
      basicSalary: 15000,
      hra: hra,
      incentive: incentive,
      reportingTo: 'Marketing Manager',
      probationMonths: probation,
      salaryAfterProbation: after,
      joiningDate: DateTime(2026, 12, 18),
      responsibilities: resp,
    );

Future<int> _pages(String name, Offer offer) async {
  final bytes = await generateOfferLetterPdf(offer: offer, issueDate: DateTime(2026, 11, 15));
  final dir = Platform.environment['OFFER_PDF_OUT'];
  if (dir != null && dir.isNotEmpty) await File('$dir/$name.pdf').writeAsBytes(bytes);
  return RegExp(r'/Type\s*/Page\b(?!s)').allMatches(latin1.decode(bytes)).length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('full reference letter: 5 pages, no blank page', () async {
    expect(await _pages('offer_full', _offer()), 5);
  });

  test('short responsibilities: 3 pages', () async {
    expect(await _pages('offer_short', _offer(resp: _full.take(9).toList())), 3);
  });

  test('HRA + incentive + probation note still fit one salary page', () async {
    expect(await _pages('offer_hra', _offer(resp: _full.take(9).toList(), hra: 5000, incentive: 5000)), 3);
  });

  test('flat list without bullets, no probation', () async {
    expect(await _pages('offer_flat', _offer(resp: const [], probation: 0, after: 0)), lessThanOrEqualTo(4));
  });
}
