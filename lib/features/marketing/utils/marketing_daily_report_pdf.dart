import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:nizan_crm/core/utils/branded_pdf.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';
import '../data/daily_report_models.dart';

// The Daily EOD as a PDF, laid out like the team's template (Social Media / Production pages): "-" for a blank number,
// NOT REPORTED for ads nobody filled in. The built-in PDF fonts have no rupee sign, so money prints as "Rs.".

const _ink = PdfColors.grey900;
const _muted = PdfColors.grey700;
const _line = PdfColor.fromInt(0xFFE3D9D0);

/// [pdfSafe], and a typed rupee sign ("₹25,000") as "Rs. 25,000": the built-in fonts have no ₹, it would print as a box.
String _safe(Object? v) => pdfSafe(v).replaceAll(RegExp(r'₹\s*'), 'Rs. ');

String _d(num? n) => _safe(dash(n)).replaceAll('–', '-');
String _t(String s) => s.trim().isEmpty ? '-' : _safe(s.trim());
String _day(String s) {
  final d = DateTime.tryParse(s);
  return d == null ? _t(s) : DateFormat('d MMM yyyy').format(d);
}

String _time(String hhmm) {
  final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(hhmm);
  if (m == null) return '-';
  return _safe(DateFormat('h:mm a').format(DateTime(2000, 1, 1, int.parse(m.group(1)!), int.parse(m.group(2)!))));
}

pw.Widget _section(String title) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 12, bottom: 6),
  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  color: kPdfBrand,
  child: pw.Text(
    _safe(title).toUpperCase(),
    style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 0.6),
  ),
);

pw.Widget _sub(String title) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 7, bottom: 4),
  child: pw.Text(
    _safe(title),
    style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: kPdfBrand),
  ),
);

/// label | value rows, two pairs per line.
pw.Widget _pairs(List<(String, String)> items) {
  final rows = <pw.TableRow>[];
  for (var i = 0; i < items.length; i += 2) {
    final a = items[i];
    final b = i + 1 < items.length ? items[i + 1] : null;
    pw.Widget k(String s) => pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(_safe(s), style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
    );
    pw.Widget v(String s) => pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(
        s,
        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _ink),
      ),
    );
    rows.add(pw.TableRow(children: [k(a.$1), v(a.$2), k(b?.$1 ?? ''), v(b?.$2 ?? '')]));
  }
  return pw.Table(
    border: pw.TableBorder.all(color: _line, width: 0.6),
    columnWidths: const {0: pw.FlexColumnWidth(1.1), 1: pw.FlexColumnWidth(1.4), 2: pw.FlexColumnWidth(1.1), 3: pw.FlexColumnWidth(1.4)},
    children: rows,
  );
}

pw.Widget _grid(List<String> header, List<List<String>> rows, {Map<int, pw.TableColumnWidth>? widths}) => pw.TableHelper.fromTextArray(
  headers: header.map(_safe).toList(),
  data: rows,
  border: pw.TableBorder.all(color: _line, width: 0.6),
  headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: kPdfBrand),
  headerDecoration: const pw.BoxDecoration(color: kPdfBrandLt),
  cellStyle: const pw.TextStyle(fontSize: 8.5, color: _ink),
  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
  columnWidths: widths,
  cellAlignments: {for (var i = 1; i < header.length; i++) i: pw.Alignment.center},
);

pw.Widget _lines(List<String> items, {String empty = '-'}) {
  final filled = items.where((x) => x.trim().isNotEmpty).toList();
  if (filled.isEmpty) return pw.Text(empty, style: const pw.TextStyle(fontSize: 9, color: _muted));
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < filled.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Text('${i + 1}. ${_safe(filled[i])}', style: const pw.TextStyle(fontSize: 9, color: _ink)),
        ),
    ],
  );
}

List<pw.Widget> _social(SocialPart s) {
  int? of(PageCounts p, int k) => [p.posts, p.reels, p.trialReels, p.stories, p.drafts, p.collab][k];
  const labels = ['Posts', 'Reels', 'Trial reels', 'Stories', 'Drafts ready', 'Collab'];
  String total(int k) {
    final vals = [for (final b in kBrands) of(s.pages[b]!, k)];
    return vals.every((v) => v == null) ? '-' : '${vals.fold<int>(0, (a, v) => a + (v ?? 0))}';
  }

  final adsBlank = !s.adsReported && !s.adsFilled;
  return [
    _section('Social Media Daily EOD'),
    _sub('Posted today'),
    _grid(
      ['', 'Team N Makeovers', 'Team N Kerala', 'Total'],
      [
        for (var k = 0; k < labels.length; k++) [labels[k], _d(of(s.pages['main']!, k)), _d(of(s.pages['kerala']!, k)), total(k)],
      ],
      widths: const {0: pw.FlexColumnWidth(1.6), 1: pw.FlexColumnWidth(1), 2: pw.FlexColumnWidth(1), 3: pw.FlexColumnWidth(0.7)},
    ),
    _sub('Leads today'),
    _pairs([
      ('IG - Team N Makeovers', _d(s.igMain)),
      ('IG - Team N Kerala', _d(s.igKerala)),
      ('WhatsApp', _d(s.whatsapp)),
      (
        'Total',
        s.igMain == null && s.igKerala == null && s.whatsapp == null ? '-' : '${(s.igMain ?? 0) + (s.igKerala ?? 0) + (s.whatsapp ?? 0)}',
      ),
    ]),
    _sub('Meta ads today'),
    if (adsBlank)
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _muted, width: 0.6)),
        child: pw.Text(
          'NOT REPORTED',
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _muted),
        ),
      )
    else
      _pairs([
        ('Spend', s.spend == null ? '-' : 'Rs. ${NumberFormat('#,##,##0.##', 'en_IN').format(s.spend)}'),
        ('Reach', _d(s.reach)),
        ('Clicks', _d(s.clicks)),
        ('Leads', _d(s.adLeads)),
        ('Best ad', _t(s.bestAd)),
      ]),
    _sub('Other platforms'),
    _pairs([for (final k in kOtherPlatforms) (kOtherPlatformLabel[k]!, _d(s.otherPlatforms[k]))]),
  ];
}

List<pw.Widget> _watch(CompetitorWatch w) {
  final er = w.engagementRate ?? w.liveEngagementRate;
  List<pw.Widget> texts(String title, List<(String, String)> items) {
    final filled = items.where((x) => x.$2.trim().isNotEmpty).toList();
    if (filled.isEmpty) return const [];
    return [
      _sub(title),
      _pairs([for (final (k, v) in filled) (k, _safe(v))]),
    ];
  }

  return [
    _section('Competitor watch'),
    _pairs([
      ('Competitor', _t(w.displayName)),
      ('Category / type', [w.category, tierLabel(w.tier)].where((x) => x.isNotEmpty).join(' / ').ifBlank('-')),
      ('Followers', _d(w.followers)),
      ('Posts / week', _d(w.postsPerWeek)),
      ('Avg likes', _d(w.avgLikes)),
      ('Avg comments', _d(w.avgComments)),
      ('Engagement rate', er == null ? '-' : '$er%'),
      ('Content mix', _t(w.contentMix)),
    ]),
    ...texts('Content', [
      (
        'Best post',
        [
          w.bestPostLink,
          if (w.bestPostViews != null) '${dash(w.bestPostViews)} views',
          if (w.bestPostLikes != null) '${dash(w.bestPostLikes)} likes',
        ].where((x) => x.isNotEmpty).join(' | '),
      ),
      ('Common thread', w.commonThread),
      ('Hooks & captions', w.hooksCaptions),
      ('Hashtags', w.hashtags),
      ('Trending audio', w.trendingAudio == null ? '' : yesNoDash(w.trendingAudio)),
    ]),
    ...texts('Highlights', [
      ('Pricing', w.pricing),
      ('Reviews', w.reviews),
      ('FAQs', w.faqs),
      ('Bookings', w.bookings),
      ('Collaborations', w.collaborations),
    ]),
    ...texts('Other platforms', [('YouTube', w.youtube), ('Facebook', w.facebook), ('WhatsApp Business', w.whatsappBusiness)]),
    ...texts('Paid ads', [
      ('Format', w.adFormat),
      ('Offer / hook', w.offerHook),
      ('CTA', w.cta),
      ('Running since', w.runningSince.isEmpty ? '' : '${_day(w.runningSince)}${w.daysLive == null ? '' : ' (${w.daysLive} days)'}'),
      ('Leads go to', w.leadsGoTo),
    ]),
    ...texts('Online presence', [
      (
        'Google rating',
        w.googleRating == null ? '' : '${dash(w.googleRating)}/5${w.reviewCount == null ? '' : ' (${dash(w.reviewCount)} reviews)'}',
      ),
      ('Replies to reviews', w.replies == null ? '' : yesNoDash(w.replies)),
      ('Website', w.website),
      ('SEO rank', w.seoRank),
      ('Social proof', w.socialProof),
    ]),
    ...texts('Client feedback', [('Weakness', w.weakness), ('Complaints', w.complaints), ('Praise', w.praise), ('Sentiment', w.sentiment)]),
    ...texts('Team & operations', [
      ('Team size', w.teamSize == null ? '' : dash(w.teamSize)),
      ('Academy', w.academy == null ? '' : '${yesNoDash(w.academy)}${w.academyFee.isEmpty ? '' : ' - ${w.academyFee}'}'),
      ('Events / day', w.eventsPerDay == null ? '' : dash(w.eventsPerDay)),
      ('Branches', w.branches),
    ]),
    ...texts('Takeaways for us', [('Gap', w.gap), ('Idea to adapt', w.ideaToAdapt), ('Pricing move', w.pricingMove)]),
  ];
}

List<pw.Widget> _production(ProductionPart p) {
  final ideas = p.ideas.where((i) => !i.isEmpty).toList();
  return [
    _section('Production Daily EOD'),
    _sub('Ideation'),
    _pairs([('Collected from', _t(p.collectedFrom)), ('Best hook', _t(p.bestHook))]),
    if (ideas.isNotEmpty) ...[
      pw.SizedBox(height: 4),
      _grid(
        ['Idea', 'Format', 'Goal'],
        [
          for (final i in ideas) [_t(i.title), _t(i.format), _t(i.goal)],
        ],
      ),
    ],
    _sub('Pipeline today'),
    _pairs([
      ('Plans', _d(p.plans)),
      ('Storyboards', _d(p.storyboards)),
      ('Shot', _d(p.shot)),
      ('Uploaded', _d(p.uploaded)),
      ('Assigned to editors', _d(p.assigned)),
      ('Stuck', _t(p.stuck)),
      ('Dropbox folder', _t([p.folderName, p.folderLink].where((x) => x.isNotEmpty).join(' - '))),
      ('Turnaround', p.turnaroundHours == null ? '-' : '${_d(p.turnaroundHours)} h'),
      ('Next owner', _t(p.nextOwner)),
    ]),
    _sub('Editor assignment log'),
    if (p.editorLog.isEmpty)
      pw.Text('-', style: const pw.TextStyle(fontSize: 9, color: _muted))
    else
      _grid(
        ['Video', 'Storyboard', 'Dropbox', 'Editor', 'Due', 'Status'],
        [
          for (final e in p.editorLog)
            [
              _t(e.video),
              e.storyboardLink.isEmpty ? '-' : 'link',
              e.dropboxLink.isEmpty ? '-' : 'link',
              _t(e.editor),
              e.due.isEmpty ? '-' : _day(e.due),
              _t(e.status),
            ],
        ],
        widths: const {
          0: pw.FlexColumnWidth(2),
          1: pw.FlexColumnWidth(0.9),
          2: pw.FlexColumnWidth(0.9),
          3: pw.FlexColumnWidth(1.2),
          4: pw.FlexColumnWidth(1.1),
          5: pw.FlexColumnWidth(1.2),
        },
      ),
    _sub('Shoot coordination'),
    _pairs([
      ('When', _t(p.shootWhen)),
      ('Location', _t(p.shootLocation)),
      ('Artist & model confirmed', yesNoDash(p.artistModelConfirmed).replaceAll('–', '-')),
      ('Props', _t(p.props)),
      ('Permissions', _t(p.permissions)),
    ]),
    _sub('After the shoot'),
    _pairs([
      ('Raw backed up', yesNoDash(p.rawBackedUp).replaceAll('–', '-')),
      ('Edited cut', _t(p.editedCut)),
      ('Revision rounds', _d(p.revisionRounds)),
      ('Approved by', _t(p.approvedBy)),
      ('Approved on', p.approvedOn.isEmpty ? '-' : _day(p.approvedOn)),
      ('Scheduled', _t([p.scheduledPlatform, if (p.scheduledOn.isNotEmpty) _day(p.scheduledOn)].where((x) => x.isNotEmpty).join(' | '))),
    ]),
  ];
}

extension on String {
  String ifBlank(String other) => trim().isEmpty ? other : this;
}

Future<Uint8List> buildDailyReportPdfBytes(DailyReport r, {required String memberName, String roleName = ''}) async {
  final doc = pw.Document();
  final logo = await brandedPdfLogo();
  final pages = r.pages.map((x) => kReportPageLabel[x]).join(' + ');
  final printed = _safe(DateFormat('d MMM yyyy, h:mm a').format(DateTime.now()));

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 26),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Printed $printed', style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
          pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
        ],
      ),
      build: (ctx) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logo != null) ...[
              pw.SizedBox(height: 40, width: 40, child: pw.Image(logo, fit: pw.BoxFit.contain)),
              pw.SizedBox(width: 10),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'TEAM N MAKEOVERS - MARKETING DEPARTMENT',
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: kPdfBrand),
                  ),
                  pw.Text(
                    _safe('$pages Daily EOD Report'),
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _ink),
                  ),
                ],
              ),
            ),
            pw.Text(
              r.isSubmitted ? 'SUBMITTED' : 'DRAFT',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: r.isSubmitted ? PdfColors.green800 : PdfColors.orange800,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 2, color: kPdfBrand),
        pw.SizedBox(height: 8),
        _pairs([
          ('Name', _t(memberName)),
          ('Role', _t(roleName)),
          ('Date', _day(r.date)),
          ('Reporting manager', _t(r.managerName)),
          ('In time', _time(r.inTime)),
          ('Out time', _time(r.outTime)),
          ('Hours', r.hours == null ? '-' : '${_d(r.hours)} h'),
          ('Submitted', r.submittedAt == null ? '-' : _safe(DateFormat('d MMM, h:mm a').format(r.submittedAt!))),
        ]),
        if (r.social != null) ..._social(r.social!),
        if (r.social != null && r.watch.hasCompetitor) ..._watch(r.watch),
        if (r.production != null) ..._production(r.production!),
        _section('Wrap-up'),
        _sub('Also done today'),
        _lines(r.alsoDone),
        _sub('Priorities for tomorrow'),
        _lines(r.priorities),
        _sub('Blockers'),
        pw.Text(
          r.blockers.trim().isEmpty ? 'None' : _safe(r.blockers.trim()),
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: r.blockers.trim().isEmpty ? _muted : PdfColors.red800),
        ),
      ],
    ),
  );
  return doc.save();
}

String _fileName(DailyReport r, String memberName) => 'Daily_EOD_${memberName.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}_${r.date}.pdf';

Future<void> downloadDailyReportPdf(DailyReport r, {required String memberName, String roleName = ''}) async {
  final bytes = await buildDailyReportPdfBytes(r, memberName: memberName, roleName: roleName);
  await saveFileBytes(_fileName(r, memberName), bytes, mime: 'application/pdf');
}

Future<void> printDailyReportPdf(DailyReport r, {required String memberName, String roleName = ''}) async {
  final bytes = await buildDailyReportPdfBytes(r, memberName: memberName, roleName: roleName);
  await Printing.layoutPdf(onLayout: (_) => bytes, name: _fileName(r, memberName));
}
