import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// WHOSE WORK a post is — the artists' portfolio (backend utils/postCredit.js): the work behind it, the artists credited, and how they
// were found. Read from GET /api/content/:id/credit; the artists a post can be credited to from GET /api/content/credit-artists.

String _s(dynamic v) => v?.toString() ?? '';

/// One artist a post is (or can be) credited to.
class CreditArtist {
  const CreditArtist({required this.id, required this.name, this.artistRole = '', this.instagram = '', this.profileImage = '', this.associate = false});
  final String id, name, artistRole, instagram, profileImage;

  /// an outsource associate artist (no login; her works still show under her name)
  final bool associate;
  factory CreditArtist.fromJson(Map<String, dynamic> j) => CreditArtist(
        id: _s(j['id']),
        name: _s(j['name']),
        artistRole: _s(j['artistRole']),
        instagram: _s(j['instagram']),
        profileImage: _s(j['profileImage']),
        associate: j['associate'] == true,
      );
  String get subtitle => [if (artistRole == 'assistant') 'Assistant' else 'Artist', if (associate) 'associate', if (instagram.isNotEmpty) '@$instagram'].join(' · ');
}

/// The work (booking) a post shows.
class CreditWork {
  const CreditWork({required this.id, this.bookingNumber = '', this.customerName = '', this.service = '', this.eventDay = ''});
  final String id, bookingNumber, customerName, service, eventDay;
  factory CreditWork.fromJson(Map<String, dynamic> j) =>
      CreditWork(id: _s(j['id']), bookingNumber: _s(j['bookingNumber']), customerName: _s(j['customerName']), service: _s(j['service']), eventDay: _s(j['eventDay']));
  String get label => [if (bookingNumber.isNotEmpty) '#$bookingNumber', if (customerName.isNotEmpty) customerName].join(' · ');
}

class PostCredit {
  const PostCredit({this.creditSource = '', this.work, this.artists = const [], this.workTags = const []});

  /// 'work' (the work's artists), 'caption' (@handles in the caption), 'manual' (picked by Marketing), '' (nobody yet)
  final String creditSource;
  final CreditWork? work;
  final List<CreditArtist> artists;
  final List<String> workTags;
  factory PostCredit.fromJson(Map<String, dynamic> j) => PostCredit(
        creditSource: _s(j['creditSource']),
        work: j['work'] is Map ? CreditWork.fromJson(Map<String, dynamic>.from(j['work'] as Map)) : null,
        artists: ((j['artists'] as List?) ?? const []).whereType<Map>().map((e) => CreditArtist.fromJson(Map<String, dynamic>.from(e))).toList(),
        workTags: ((j['workTags'] as List?) ?? const []).map(_s).toList(),
      );
}

/// How a post's artists were found, in words.
String creditSourceLabel(String source) => switch (source) {
      'work' => 'Credited from the work',
      'caption' => 'Credited from the caption (@handles)',
      'manual' => 'Credited by Marketing',
      _ => 'Not credited to an artist yet',
    };

class PostCreditService {
  PostCreditService(this._dio);
  final Dio _dio;

  Future<PostCredit> credit(String postId) async {
    try {
      final res = await _dio.get('/content/$postId/credit');
      return PostCredit.fromJson(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: 'load who the post is credited to');
    }
  }

  Future<List<CreditArtist>> artists({String q = ''}) async {
    try {
      final res = await _dio.get('/content/credit-artists', queryParameters: {if (q.trim().isNotEmpty) 'q': q.trim()});
      return ((res.data as List?) ?? const []).whereType<Map>().map((e) => CreditArtist.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (e) {
      throw AppException(e, action: 'load the artists');
    }
  }
}

final postCreditServiceProvider = Provider<PostCreditService>((ref) => PostCreditService(ref.watch(dioProvider)));

final postCreditProvider = FutureProvider.autoDispose.family<PostCredit, String>((ref, id) => ref.watch(postCreditServiceProvider).credit(id), retry: (_, _) => null);

final creditArtistsProvider = FutureProvider.autoDispose.family<List<CreditArtist>, String>((ref, q) => ref.watch(postCreditServiceProvider).artists(q: q), retry: (_, _) => null);

/// The @handles a caption tags (lower case, each once) — the same reading as the server's (backend utils/instagramHandle.js).
List<String> handlesInCaption(String caption) {
  final out = <String>[];
  for (final m in RegExp(r'(^|[^\w.@])@([A-Za-z0-9._]{1,30})').allMatches(caption)) {
    final h = m.group(2)!.replaceAll(RegExp(r'\.+$'), '').toLowerCase();
    if (h.isNotEmpty && !out.contains(h)) out.add(h);
  }
  return out;
}
