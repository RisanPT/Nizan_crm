import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/lead_activity.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_leads_screen.dart' show kDefaultLeadSource, kLeadSourceFilters, kLeadSources, coerceLeadSource;

// The CRM lead fields the Marketing Lead Report reads: how a follow-up is done (LeadActivity.channel) and "Website" as a lead source.

void main() {
  group('follow-up type (channel)', () {
    test('reads and writes the channel; an older entry without one reads as not said', () {
      final a = LeadActivity.fromJson({'_id': 'a1', 'leadId': 'l1', 'type': 'followup', 'channel': 'whatsapp', 'scheduledDate': '2026-11-20T06:30:00.000Z', 'status': 'Pending'});
      expect(a.channel, 'whatsapp');
      expect(a.toJson()['channel'], 'whatsapp');
      final old = LeadActivity.fromJson({'_id': 'a2', 'leadId': 'l1', 'type': 'followup', 'scheduledDate': '2026-11-20T06:30:00.000Z'});
      expect(old.channel, '');
      expect(old.toJson().containsKey('channel'), isFalse, reason: 'nothing is invented for an entry that never had one');
    });

    test('the choices are the server\'s list (call, WhatsApp, visit, meeting, other), with plain labels', () {
      expect(kFollowUpChannels.map((c) => c.$1), ['call', 'whatsapp', 'visit', 'meeting', 'other']);
      expect(followUpChannelName('whatsapp'), 'WhatsApp');
      expect(followUpChannelName('meeting'), 'Meeting');
      expect(followUpChannelName(''), '');
      expect(followUpChannelName('pigeon'), '');
    });
  });

  group('lead source', () {
    test('only the four lead sources (2026-12-08); WhatsApp is the default', () {
      expect(kLeadSources, ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad']);
      expect(kDefaultLeadSource, 'WhatsApp');
      expect(kLeadSourceFilters, ['All', 'Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad']);
    });

    test('older spellings are read as one of the four', () {
      const cases = {
        '': 'WhatsApp',
        'WhatsApp (Organic)': 'WhatsApp',
        'wa': 'WhatsApp',
        'IG Leads — Main Page': 'Instagram',
        'IG Leads — Kerala Page': 'Instagram',
        'Instagram Leads': 'Instagram',
        'instagram': 'Instagram',
        'Paid Ads Leads': 'Meta Ad',
        'Trial Campaign Leads': 'Meta Ad',
        'IG ads': 'Meta Ad',
        'Facebook': 'Meta Ad',
        'Meta Ad': 'Meta Ad',
        'YouTube': 'Profile Awareness',
        'Reference': 'Profile Awareness',
        'Walk-in': 'Profile Awareness',
        'Website': 'Profile Awareness',
        'Webinar': 'Profile Awareness',
        'Other': 'Profile Awareness',
        'Profile Awareness': 'Profile Awareness',
      };
      cases.forEach((raw, want) => expect(coerceLeadSource(raw), want, reason: raw));
    });
  });
}
