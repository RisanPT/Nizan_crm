// Who did which part of a finished work (Makeup / Hair / Saree draping): the models read it, the line says it, the editor changes it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/credits_editor.dart';
import 'package:nizan_crm/features/portfolio/presentation/skills_chips.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

void main() {
  group('the models', () {
    test('a post names each person with her part; one sent without names is named from its artists', () {
      final p = OthersPost.fromJson({
        'id': 'p1',
        'artists': [
          {'id': 'a', 'name': 'Nihala'},
          {'id': 'b', 'name': 'Sana'},
        ],
        'credits': [
          {'id': 'a', 'name': 'Nihala', 'part': 'makeup'},
          {'employeeId': 'b', 'part': 'draping'},
        ],
      });
      expect(p.credits, [(id: 'a', name: 'Nihala', part: 'makeup'), (id: 'b', name: 'Sana', part: 'draping')]);
      expect(OthersPost.fromJson({'id': 'x'}).credits, isEmpty, reason: 'an older server: none');
    });

    test('her parts, her skills, the finder\'s likely parts, the skills the filters offer', () {
      expect(
        MyPost.fromJson({
          'id': 'm',
          'myParts': ['hair', 'draping'],
        }).myParts,
        ['hair', 'draping'],
      );
      expect(
        PortfolioMe.fromJson({
          'employeeId': 'e',
          'skills': ['draping'],
        }).skills,
        ['draping'],
      );
      expect(
        PortfolioArtist.fromJson({
          'id': 'e',
          'name': 'Sana',
          'skills': ['hair'],
        }).skills,
        ['hair'],
      );
      final w = GalleryWork.fromJson({
        'bookingId': 'b',
        'day': '2026-11-20',
        'artists': [
          {
            'id': 'a',
            'name': 'Nihala',
            'role': 'Lead Artist',
            'parts': ['makeup'],
            'skills': ['makeup'],
          },
          {'id': 'b', 'name': 'Sana', 'role': 'Assistant'},
        ],
      });
      expect([for (final a in w.artists) '${a.name}:${a.parts.join('+')}'], ['Nihala:makeup', 'Sana:']);
      expect(
        PortfolioFilters.fromJson({
          'skills': [
            {'value': 'hair', 'posts': 2},
          ],
        }).skills,
        [(value: 'hair', posts: 2)],
      );
    });

    test('the part filter goes to the server, and a new filter starts at page 1', () {
      const q = OthersQuery(page: 3);
      final next = q.copyWith(part: 'hair');
      expect([next.page, next.query['part'], next.filtered], [1, 'hair', true]);
      expect(next.copyWith(part: '').query.containsKey('part'), isFalse);
      expect(next == q.copyWith(part: 'hair'), isTrue);
    });

    test('the body sent: who and which part — nothing when the server should guess', () {
      expect(creditsBody(null), isEmpty);
      expect(creditsBody([(id: 'a', name: 'Nihala', part: 'makeup'), (id: 'b', name: '', part: '')]), {
        'credits': [
          {'employeeId': 'a', 'part': 'makeup'},
          {'employeeId': 'b', 'part': ''},
        ],
      });
    });
  });

  test('the credit line: each part with who did it, in order; two on one part; nobody\'s part set last', () {
    expect(
      creditLine([
        (id: 'b', name: 'Sana', part: 'draping'),
        (id: 'a', name: 'Nihala', part: 'makeup'),
        (id: 'c', name: 'Riya', part: 'hair'),
        (id: 'd', name: 'Anu', part: 'hair'),
      ]),
      'Makeup · Nihala   Hair · Riya & Anu   Saree draping · Sana',
    );
    expect(creditLine([(id: 'a', name: 'Nihala', part: 'makeup'), (id: 'b', name: 'Sana', part: '')]), 'Makeup · Nihala   Sana');
    expect(creditLine(const []), '');
    expect([partLabel('draping'), partLabel(''), partLabel('nails')], ['Saree draping', 'Part not set', 'nails']);
  });

  test('the lead name (the player\'s avatar): the first the credit line shows — makeup, hair, draping, then no part', () {
    expect(leadCredit([(id: 'c', name: 'Riya', part: 'hair'), (id: 'a', name: 'Nihala', part: 'makeup')]), 'Nihala');
    expect(leadCredit([(id: 'b', name: 'Sana', part: ''), (id: 'c', name: 'Riya', part: 'draping')]), 'Riya');
    expect(leadCredit([(id: 'b', name: 'Sana', part: '')]), 'Sana');
    expect(leadCredit(const []), '');
  });

  test('the player\'s avatar photo: the lead person\'s (no credits: the first artist\'s); none → \'\'', () {
    final p = OthersPost.fromJson({
      'id': 'x',
      'artists': [
        {'id': 'b', 'name': 'Anu'},
        {'id': 'a', 'name': 'Nihala'},
      ],
      'credits': [
        {'id': 'b', 'name': 'Anu', 'part': 'hair'},
        {'id': 'a', 'name': 'Nihala', 'part': 'makeup'},
      ],
      'photos': {'a': 'https://api.test/photos/nihala', 'b': ''},
    });
    expect(p.photos, {'a': 'https://api.test/photos/nihala'}, reason: 'an empty one is left out');
    expect(leadCreditOf(p.credits)?.id, 'a');
    expect(p.avatarPhoto, 'https://api.test/photos/nihala', reason: 'makeup leads');
    final noCredits = OthersPost.fromJson({
      'id': 'y',
      'artists': [
        {'id': 'b', 'name': 'Anu'},
      ],
      'photos': {'b': 'https://api.test/photos/anu'},
    });
    expect(noCredits.avatarPhoto, 'https://api.test/photos/anu');
    expect(OthersPost.fromJson({'id': 'z'}).avatarPhoto, '', reason: 'an older server: no photos');
    expect(leadCreditOf(const []), isNull);
  });

  test('the editor\'s people: from a work day, from credits (one person on two parts is one row); what they credit', () {
    final people = CreditPerson.ofCredits([
      (id: 'a', name: 'Nihala', part: 'makeup'),
      (id: 'b', name: 'Sana', part: 'hair'),
      (id: 'b', name: 'Sana', part: 'draping'),
    ]);
    expect([for (final p in people) '${p.name}:${(p.parts.toList()..sort()).join('+')}'], ['Nihala:makeup', 'Sana:draping+hair']);
    people.last.on = false;
    expect(creditsOf(people), [(id: 'a', name: 'Nihala', part: 'makeup')]);
    people
      ..last.on = true
      ..first.parts.clear();
    expect(creditsOf(people), [
      (id: 'a', name: 'Nihala', part: ''),
      (id: 'b', name: 'Sana', part: 'hair'),
      (id: 'b', name: 'Sana', part: 'draping'),
    ]);
    final w = GalleryWork.fromJson({
      'bookingId': 'b',
      'day': 'd',
      'artists': [
        {'id': '', 'name': 'Old name'},
        {
          'id': 'a',
          'name': 'Nihala',
          'parts': ['makeup'],
        },
      ],
    });
    expect([for (final p in CreditPerson.ofWork(w)) p.id], ['a'], reason: 'someone with no record cannot be credited');
  });

  testWidgets('the editor: a part per chip, a person off and on, "Part not set", nobody → said; 390 wide fits', (t) async {
    t.view.physicalSize = const Size(390, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final people = [
      CreditPerson(id: 'a', name: 'Nihala', role: 'Lead Artist', parts: {'makeup'}),
      CreditPerson(id: 'b', name: 'Sana', role: 'Assistant'),
    ];
    var changes = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          portfolioArtistsProvider.overrideWith(
            (ref) async => const [
              PortfolioArtist(id: 'c', name: 'Riya', artistRole: 'assistant', skills: ['draping', 'hair']),
            ],
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
          home: Scaffold(
            body: SingleChildScrollView(
              child: CreditsEditor(people: people, onChanged: () => changes++),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('credit_unset_b')), findsOneWidget);
    await t.tap(find.byKey(const Key('credit_b_hair')));
    await t.pump();
    expect(
      [changes, people.last.parts, find.byKey(const Key('credit_unset_b')).evaluate().length],
      [
        1,
        {'hair'},
        0,
      ],
    );
    await t.tap(find.byKey(const Key('credit_on_a')));
    await t.tap(find.byKey(const Key('credit_on_b')));
    await t.pump();
    expect(find.byKey(const Key('credit_none')), findsOneWidget);
    expect(creditsOf(people), isEmpty);
    // someone else: several skills — her part is for the Creative Director to pick
    await t.tap(find.byKey(const Key('credit_add_someone')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('credit_person_c')));
    await t.pumpAndSettle();
    expect(people.last.id, 'c');
    expect(find.byKey(const Key('credit_unset_c')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('skills on Staff Details', () {
    Future<_Skills> pump(WidgetTester t, String role) async {
      final f = _Skills();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            portfolioServiceProvider.overrideWithValue(f),
            effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString(role), const {}, roleKey: role)),
          ],
          child: MaterialApp(
            theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
            home: const Scaffold(
              body: PortfolioSkillsRow(employeeId: 'e2', skills: ['hair']),
            ),
          ),
        ),
      );
      return f;
    }

    testWidgets('HR sets them: each tap saves, in the parts\' order', (t) async {
      final f = await pump(t, 'hr');
      await t.tap(find.byKey(const Key('skill_draping')));
      await t.pumpAndSettle();
      expect(f.saved, [
        ['hair', 'draping'],
      ]);
      expect(t.widget<FilterChip>(find.byKey(const Key('skill_draping'))).selected, isTrue);
    });

    testWidgets('a salesperson only reads them', (t) async {
      final f = await pump(t, 'sales');
      expect(find.byKey(const Key('skill_hair')), findsNothing);
      expect(find.text('Hair'), findsOneWidget);
      expect(f.saved, isEmpty);
    });
  });
}

class _Skills extends PortfolioService {
  _Skills() : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final saved = <List<String>>[];
  @override
  Future<List<String>> setSkills(String employeeId, List<String> skills) async {
    saved.add(skills);
    return skills;
  }
}
