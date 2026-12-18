import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;

// One Marketing access rule for the menu, the routes and the server (Marketing flow audit TM-6 / TM-11 / TM-18, 2026-12-17).
void main() {
  test('the Team Dashboard and EOD: the menu and the route agree (TM-11)', () {
    const onlyCampaigns = Access(AppRole.unknown, {'marketing.campaigns'});
    expect(onlyCampaigns.canManageMarketing, isTrue, reason: 'the Marketing menu opens for any marketing.* screen');
    expect(onlyCampaigns.canSeeMarketingTeam, isFalse, reason: 'the menu used to show Team Dashboard here…');
    expect(isRouteAllowed('/marketing/team', onlyCampaigns), isFalse, reason: '…and the route sent them home');
    expect(isRouteAllowed('/marketing/eod', onlyCampaigns), isFalse);
    const whole = Access(AppRole.unknown, {'marketing'});
    expect([whole.canSeeMarketingTeam, isRouteAllowed('/marketing/team', whole), isRouteAllowed('/marketing/eod', whole)], [true, true, true]);
    const eodOnly = Access(AppRole.unknown, {'marketing.eod'});
    expect([eodOnly.canSeeMarketingTeam, isRouteAllowed('/marketing/team?tab=tasks', eodOnly), isRouteAllowed('/marketing/eod', eodOnly)], [true, true, true]);
  });

  test('the Marketing Manager through the team (an HR login heading Marketing) gets the Marketing screens (TM-18)', () {
    final session = AuthSession.fromJson({
      'token': 't',
      'user': {'id': 'u1', 'name': 'Hana', 'email': 'h@x.test', 'role': 'hr', 'permissions': ['hr'], 'marketingManager': true},
    });
    expect(session.marketingManager, isTrue);
    expect(AuthSession.fromJson(session.toJson()).marketingManager, isTrue, reason: 'kept across restarts');
    final a = Access.of(session);
    expect([a.canManageMarketing, a.canSeeMarketingTeam], [true, true]);
    for (final path in ['/marketing/team', '/marketing/eod', '/marketing/competitors', '/marketing/campaigns', '/marketing/coordinations']) {
      expect(isRouteAllowed(path, a), isTrue, reason: path);
    }
    final plainHr = Access.of(AuthSession.fromJson({'token': 't', 'user': {'id': 'u2', 'name': 'Ravi', 'email': 'r@x.test', 'role': 'hr', 'permissions': ['hr']}}));
    expect([plainHr.canManageMarketing, plainHr.canSeeMarketingTeam, isRouteAllowed('/marketing/team', plainHr)], [false, false, false]);
  });

  test('marketing_manager / marketing_executive keep the Marketing screens with the permission the server now gives them (TM-6)', () {
    for (final role in ['marketing_manager', 'marketing_executive']) {
      final a = Access.of(AuthSession.fromJson({'token': 't', 'user': {'id': 'u', 'name': 'M', 'email': 'm@x.test', 'role': role, 'permissions': ['marketing']}}));
      expect([a.canManageMarketing, a.canSeeMarketingTeam, isRouteAllowed('/marketing/competitors', a)], [true, true, true], reason: role);
    }
  });
}
