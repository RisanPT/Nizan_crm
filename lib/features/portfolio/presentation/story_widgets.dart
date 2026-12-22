import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart' show currentEmployeeProvider;
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_viewer.dart';
import 'package:nizan_crm/features/portfolio/services/media_upload.dart' show UploadCancelled, UploadProblem, sizeText;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart' show portfolioMeProvider;
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

// THE ARTISTS' STORIES on the Artist Gallery and the Portfolio (the user, 2026-12-11): the row of rings at the top ("Your story" first —
// tap + to post a photo or a short video for 24 hours), her profile photo (she sets her own; HR can still change it), her Highlights
// under it, and a colleague's stories and Highlights when one artist is picked. The viewer itself: story_viewer.dart.

/// Why a story is taken down — the server's list, used when the rings did not bring it.
const kStoryRemoveReasons = <StoryReason>[
  (key: 'privacy', label: 'Shows the bride or a client without their OK'),
  (key: 'quality', label: "Not up to Team N's standard"),
  (key: 'offtopic', label: 'Not about our work'),
  (key: 'other', label: 'Something else'),
];

/// How a story circle is drawn: stories not seen yet (Instagram's colours), all seen (grey), or no story (a plain photo).
enum StoryRingLook { unseen, seen, none }

/// A person's round photo (or her initials) with her story ring, and an optional badge (＋ to post, 📷 to change the photo).
class StoryAvatar extends StatelessWidget {
  const StoryAvatar({super.key, this.photo = '', required this.name, this.size = 64, this.ring = StoryRingLook.unseen, this.badge});
  final String photo, name;
  final double size;
  final StoryRingLook ring;
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final gap = ring == StoryRingLook.none ? 0.0 : size * 0.045 + 1;
    final circle = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(gap),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: ring == StoryRingLook.unseen ? Reel.ring : null,
        color: ring == StoryRingLook.seen ? const Color(0xFFD6D1D3) : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF7F1D2E),
          border: ring == StoryRingLook.none ? null : Border.all(color: Colors.white, width: size * 0.035 + 0.5),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: photo.isNotEmpty
            ? Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => _letters())
            : _letters(),
      ),
    );
    if (badge == null) return circle;
    final b = (size * 0.32).clamp(18.0, 26.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: b,
              height: b,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0095F6),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(badge, color: Colors.white, size: b * 0.62),
            ),
          ),
        ],
      ),
    );
  }

  Widget _letters() => Text(
    ReelAvatar.initials(name),
    style: TextStyle(color: Colors.white, fontSize: size * 0.32, fontWeight: FontWeight.w800),
  );
}

String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

/// One circle of a row: the avatar and a name under it.
class _Circle extends StatelessWidget {
  const _Circle({
    super.key,
    required this.avatar,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.tooltip = '',
    this.bold = false,
  });
  final Widget avatar;
  final String label, tooltip;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final child = InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 78,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              avatar,
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: Reel.soft, fontWeight: bold ? FontWeight.w700 : FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
    return tooltip.isEmpty ? child : Tooltip(message: tooltip, child: child);
  }
}

/// The row of rings at the top of the Artist Gallery and the Portfolio: "Your story" first (an artist), then every artist with a story
/// now — the ones not seen yet in colour. Nothing shows for someone who may not see them, or when there is nothing to show.
class StoriesBar extends ConsumerWidget {
  const StoriesBar({super.key, this.padding = const EdgeInsets.symmetric(horizontal: 8)});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(storiesProvider).value;
    if (feed == null) return const SizedBox.shrink();
    final mine = feed.mine;
    final others = [
      for (final r in feed.rings)
        if (!r.mine) r,
    ];
    if (others.isEmpty && !feed.canPost && mine == null) return const SizedBox.shrink();
    final reasons = feed.reasons.isEmpty ? kStoryRemoveReasons : feed.reasons;
    Future<void> open(StoryRing r) =>
        showStories(context, ref, rings: feed.rings, start: feed.rings.indexOf(r), canRemove: feed.canRemove, reasons: reasons);
    final me = feed.me;
    return SizedBox(
      key: const Key('stories_bar'),
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        children: [
          if (me != null && (feed.canPost || mine != null))
            _Circle(
              key: const Key('stories_mine'),
              tooltip: mine == null ? 'Add to your story' : 'Your story — tap to watch, hold to add',
              avatar: StoryAvatar(
                photo: me.photo,
                name: me.name,
                ring: mine == null ? StoryRingLook.none : StoryRingLook.unseen,
                badge: feed.canPost ? Icons.add_rounded : null,
              ),
              label: 'Your story',
              onTap: () => mine == null ? addStory(context, ref) : open(mine),
              onLongPress: feed.canPost ? () => addStory(context, ref) : null,
            ),
          for (final r in others)
            _Circle(
              key: Key('stories_ring_${r.employeeId}'),
              avatar: StoryAvatar(photo: r.photo, name: r.name, ring: r.seen ? StoryRingLook.seen : StoryRingLook.unseen),
              label: _first(r.name),
              bold: !r.seen,
              onTap: () => open(r),
            ),
        ],
      ),
    );
  }
}

// ── posting a story ─────────────────────────────────────────────────────────

/// Where she takes her story from.
Future<StorySource?> _chooseSource(BuildContext context, {bool photosOnly = false, String title = 'Add to your story'}) =>
    showModalBottomSheet<StorySource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          key: const Key('story_sources'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            for (final (s, icon, label) in [
              (StorySource.cameraPhoto, Icons.photo_camera_outlined, 'Take a photo'),
              if (!photosOnly) (StorySource.cameraVideo, Icons.videocam_outlined, 'Record a video (up to 60 s)'),
              (StorySource.galleryPhoto, Icons.photo_library_outlined, 'Photo from your gallery'),
              if (!photosOnly) (StorySource.galleryVideo, Icons.video_library_outlined, 'Video from your gallery'),
            ])
              ListTile(key: Key('story_source_${s.name}'), leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(c, s)),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

/// "Add to your story": pick a photo / video, a caption, share — up for 24 hours.
Future<void> addStory(BuildContext context, WidgetRef ref) async {
  final source = await _chooseSource(context);
  if (source == null || !context.mounted) return;
  StoryPick? pick;
  try {
    pick = await ref.read(storyPickerProvider)(source);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return;
  }
  if (pick == null || !context.mounted) return;
  final posted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => StoryComposer(pick: pick!),
  );
  if (posted != true || !context.mounted) return;
  refreshStories(ref);
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(const SnackBar(key: Key('story_posted'), content: Text('Your story is up for 24 hours.')));
}

/// What she picked, a caption, and Share (with how far it is sent, to Dropbox) → true: it is up; null: not sent.
class StoryComposer extends ConsumerStatefulWidget {
  const StoryComposer({super.key, required this.pick});
  final StoryPick pick;
  @override
  ConsumerState<StoryComposer> createState() => _StoryComposerState();
}

class _StoryComposerState extends ConsumerState<StoryComposer> {
  final _caption = TextEditingController();
  late final Future<Uint8List?> _photo = widget.pick.mediaType == 'photo'
      ? widget.pick.bytes().then<Uint8List?>((b) => b, onError: (_) => null)
      : Future.value(null);
  bool _cancelled = false;
  double? _sent;
  String? _error;

  int get _max => widget.pick.mediaType == 'video' ? kStoryVideoMaxBytes : kStoryPhotoMaxBytes;
  bool get _tooBig => widget.pick.size > _max;

  @override
  void dispose() {
    _cancelled = true; // a file still being sent stops at its next piece
    _caption.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() {
      _error = null;
      _sent = 0;
      _cancelled = false;
    });
    try {
      await ref
          .read(storyServiceProvider)
          .post(
            widget.pick,
            caption: _caption.text,
            cancelled: () => _cancelled,
            onProgress: (v) {
              if (mounted) setState(() => _sent = v);
            },
          );
      if (mounted) Navigator.pop(context, true);
    } on UploadCancelled {
      return;
    } on UploadProblem catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _sent = null;
        });
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      if (mounted) {
        setState(() {
          _error = friendlyErrorMessage(e);
          _sent = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyErrorMessage(e);
          _sent = null;
        });
      }
    }
  }

  void _stop() {
    _cancelled = true;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.pick.mediaType == 'video';
    final sending = _sent != null;
    return AlertDialog(
      key: const Key('story_composer'),
      title: const Text('Your story'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 4 / 5,
                  child: ColoredBox(
                    color: const Color(0xFF1A1517),
                    child: video
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.play_circle_outline_rounded, color: Colors.white70, size: 54),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  widget.pick.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                              ),
                              Text(
                                '${sizeText(widget.pick.size)} · shows up to 60 seconds',
                                style: const TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                            ],
                          )
                        : FutureBuilder<Uint8List?>(
                            future: _photo,
                            builder: (_, snap) => snap.data == null
                                ? Center(
                                    child: snap.connectionState == ConnectionState.done
                                        ? const Icon(Icons.image_outlined, color: Colors.white54, size: 48)
                                        : const CircularProgressIndicator(),
                                  )
                                : Image.memory(
                                    snap.data!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Center(child: Icon(Icons.image_outlined, color: Colors.white54, size: 48)),
                                  ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('story_caption_field'),
                controller: _caption,
                enabled: !sending,
                maxLength: 150,
                decoration: const InputDecoration(hintText: 'Add a caption…', border: OutlineInputBorder(), isDense: true),
              ),
              Text(
                'Your colleagues see it for 24 hours. The Creative Director can take it down.',
                style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor),
              ),
              if (_tooBig)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'This ${video ? 'video' : 'photo'} is ${sizeText(widget.pick.size)} — a story takes up to ${sizeText(_max)}.',
                    key: const Key('story_too_big'),
                    style: const TextStyle(color: Reel.red, fontSize: 12.5),
                  ),
                ),
              if (sending) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(key: const Key('story_progress'), value: _sent == 0 ? null : _sent),
                const SizedBox(height: 4),
                Text(_sent! >= 1 ? 'Putting it up…' : 'Sending… ${(_sent! * 100).round()}%', style: const TextStyle(fontSize: 12)),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    key: const Key('story_error'),
                    style: const TextStyle(color: Reel.red, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(key: const Key('story_cancel'), onPressed: _stop, child: Text(sending ? 'Stop' : 'Cancel')),
        FilledButton.icon(
          key: const Key('story_share'),
          onPressed: sending || _tooBig ? null : _share,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Share to story'),
        ),
      ],
    );
  }
}

// ── her profile photo ───────────────────────────────────────────────────────

/// Her avatar on her own Portfolio: the story ring when she has one up, a 📷 to change the photo. A tap: watch her story, add to it,
/// change or take off her photo.
class MyStoryAvatar extends ConsumerWidget {
  const MyStoryAvatar({super.key, required this.employeeId, required this.name, required this.photo, this.size = 84});
  final String employeeId, name, photo;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(artistStoriesProvider(employeeId)).value;
    final live = page?.stories ?? const <StoryItem>[];
    final canPost = ref.watch(storiesProvider).value?.canPost ?? false;
    return InkWell(
      key: const Key('my_story_avatar'),
      customBorder: const CircleBorder(),
      onTap: () => _actions(context, ref, page),
      child: StoryAvatar(
        photo: page?.photo ?? photo,
        name: name,
        size: size,
        ring: live.isEmpty ? StoryRingLook.none : StoryRingLook.unseen,
        badge: canPost || live.isEmpty ? Icons.photo_camera_rounded : null,
      ),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref, ArtistStories? page) async {
    final live = page?.stories ?? const <StoryItem>[];
    final canPost = ref.read(storiesProvider).value?.canPost ?? false;
    final nav = Navigator.of(context, rootNavigator: true).context; // the photo actions go on even if this avatar is rebuilt meanwhile
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          key: const Key('my_avatar_actions'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (live.isNotEmpty)
              ListTile(
                key: const Key('my_avatar_view_story'),
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('View your story'),
                onTap: () => Navigator.pop(c, 'view'),
              ),
            if (canPost)
              ListTile(
                key: const Key('my_avatar_add_story'),
                leading: const Icon(Icons.add_circle_outline_rounded),
                title: const Text('Add to your story'),
                onTap: () => Navigator.pop(c, 'add'),
              ),
            ListTile(
              key: const Key('my_avatar_change_photo'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Change profile photo'),
              onTap: () => Navigator.pop(c, 'photo'),
            ),
            if (page?.photoMine ?? false)
              ListTile(
                key: const Key('my_avatar_remove_photo'),
                leading: const Icon(Icons.delete_outline_rounded, color: Reel.red),
                title: const Text('Remove photo', style: TextStyle(color: Reel.red)),
                onTap: () => Navigator.pop(c, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (pick == 'photo' || pick == 'remove') {
      if (nav.mounted) await (pick == 'photo' ? changeProfilePhoto(nav) : removeProfilePhoto(nav));
      return;
    }
    if (!context.mounted) return;
    switch (pick) {
      case 'view':
        await showStories(context, ref, rings: [page!.ring]);
      case 'add':
        await addStory(context, ref);
    }
  }
}

/// What a photo action holds on to, read before its first wait: the app's own navigator (its sheets and dialogs open there), messenger
/// and providers. The screen it started from may be rebuilt meanwhile — the Profile page is, under an open sheet — and an action tied to
/// that screen would then quietly stop half-way; these stay.
typedef _Anchor = ({BuildContext nav, ProviderContainer providers, ScaffoldMessengerState? messenger});

_Anchor _anchorOf(BuildContext context) => (
  nav: Navigator.of(context, rootNavigator: true).context,
  providers: ProviderScope.containerOf(context, listen: false),
  messenger: ScaffoldMessenger.maybeOf(context),
);

void _tell(_Anchor at, SnackBar bar) {
  final m = at.messenger;
  if (m == null || !m.mounted) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(bar);
}

/// Her photo changed: everywhere it shows asks again (her Portfolio, the stories, the Profile screen and the app's header).
void _photoChanged(ProviderContainer p) {
  p.invalidate(portfolioMeProvider);
  p.invalidate(currentEmployeeProvider);
  p.invalidate(storiesProvider);
  p.invalidate(artistStoriesProvider);
  p.invalidate(highlightProvider);
  p.invalidate(storyArchiveProvider);
}

/// A photo SHE set (sent from the app); only that one she may take off herself. One HR set stays. The same rule as the
/// server's (utils/storyRules.js isOwnProfilePhoto): kept in Cloudinary's folder team_n_profile_photos since 21 Dec 2026
/// (HR's photos go to team_n_crm), or, set before then, shown through our own address `/api/artist-portfolio/photos/<token>`.
bool isOwnProfilePhoto(String url) =>
    _ownCloudinaryPhoto.hasMatch(url) || RegExp(r'/api/artist-portfolio/photos/[a-f0-9]{32}(?:[?#]|$)').hasMatch(url);

final _ownCloudinaryPhoto =
    RegExp(r'^https://res\.cloudinary\.com/[^/]+/image/upload/(?:[^/?#]+/)*team_n_profile_photos/[^/?#]+$');

/// The Profile screen's 📷: change her photo — or, when she set the one showing, change it or take it off.
Future<void> profilePhotoActions(BuildContext context, {required String photo}) async {
  if (!isOwnProfilePhoto(photo)) return changeProfilePhoto(context);
  final at = _anchorOf(context);
  final pick = await showModalBottomSheet<String>(
    context: at.nav,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        key: const Key('profile_photo_actions'),
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('profile_photo_change'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Change profile photo'),
            onTap: () => Navigator.pop(c, 'photo'),
          ),
          ListTile(
            key: const Key('profile_photo_remove'),
            leading: const Icon(Icons.delete_outline_rounded, color: Reel.red),
            title: const Text('Remove photo', style: TextStyle(color: Reel.red)),
            onTap: () => Navigator.pop(c, 'remove'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (!at.nav.mounted) return;
  switch (pick) {
    case 'photo':
      await changeProfilePhoto(at.nav);
    case 'remove':
      await removeProfilePhoto(at.nav);
  }
}

/// "Remove photo" — asked first (its file is deleted); her initials show instead.
Future<void> removeProfilePhoto(BuildContext context) async {
  final at = _anchorOf(context);
  final ok = await showDialog<bool>(
    context: at.nav,
    builder: (c) => AlertDialog(
      key: const Key('remove_photo_confirm'),
      title: const Text('Remove your photo?'),
      content: const Text('Your initials show instead until you put a new one.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
        FilledButton(
          key: const Key('remove_photo_yes'),
          style: FilledButton.styleFrom(backgroundColor: Reel.red),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await at.providers.read(storyServiceProvider).removeProfilePhoto();
    _photoChanged(at.providers);
    _tell(at, const SnackBar(key: Key('photo_removed'), content: Text('Your photo is removed.')));
  } catch (e) {
    _tell(at, SnackBar(content: Text(friendlyErrorMessage(e))));
  }
}

/// "Change profile photo": take or pick one, see it round, save — it is her photo everywhere in the app (HR can still change it).
Future<void> changeProfilePhoto(BuildContext context) async {
  final at = _anchorOf(context);
  final source = await _chooseSource(at.nav, photosOnly: true, title: 'Your profile photo');
  if (source == null || !at.nav.mounted) return;
  StoryPick? pick;
  try {
    pick = await at.providers.read(profilePhotoPickerProvider)(source);
  } catch (e) {
    _tell(at, SnackBar(content: Text(friendlyErrorMessage(e))));
    return;
  }
  if (pick == null || !at.nav.mounted) return;
  final saved = await showDialog<String>(
    context: at.nav,
    barrierDismissible: false,
    builder: (_) => ProfilePhotoDialog(pick: pick!),
  );
  if (saved == null) return;
  _photoChanged(at.providers);
  _tell(at, const SnackBar(key: Key('photo_saved'), content: Text('Your profile photo is changed.')));
}

/// The photo she picked, round as it will show, and Save (the server keeps it in Cloudinary).
class ProfilePhotoDialog extends ConsumerStatefulWidget {
  const ProfilePhotoDialog({super.key, required this.pick});
  final StoryPick pick;
  @override
  ConsumerState<ProfilePhotoDialog> createState() => _ProfilePhotoDialogState();
}

class _ProfilePhotoDialogState extends ConsumerState<ProfilePhotoDialog> {
  late final Future<Uint8List?> _bytes = widget.pick.bytes().then<Uint8List?>((b) => b, onError: (_) => null);
  bool _saving = false;
  String? _error;

  bool get _tooBig => widget.pick.size > kProfilePhotoMaxBytes;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final url = await ref.read(storyServiceProvider).setProfilePhoto(widget.pick);
      if (mounted) Navigator.pop(context, url);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is UploadProblem ? e.message : friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('profile_photo_dialog'),
    title: const Text('Your profile photo'),
    content: SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: SizedBox(
              width: 180,
              height: 180,
              child: FutureBuilder<Uint8List?>(
                future: _bytes,
                builder: (_, snap) => snap.data == null
                    ? ColoredBox(
                        color: Reel.tile,
                        child: Center(
                          child: snap.connectionState == ConnectionState.done
                              ? const Icon(Icons.person_outline_rounded, size: 64)
                              : const CircularProgressIndicator(),
                        ),
                      )
                    : Image.memory(
                        snap.data!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: Reel.tile, child: Icon(Icons.person_outline_rounded, size: 64)),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'It shows round (cut from the middle) — on your Portfolio, your stories and across the app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
          ),
          if (_tooBig)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'This photo is ${sizeText(widget.pick.size)} — the most is ${sizeText(kProfilePhotoMaxBytes)}.',
                style: const TextStyle(color: Reel.red, fontSize: 12.5),
              ),
            ),
          if (_saving) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const Key('profile_photo_error'),
                style: const TextStyle(color: Reel.red, fontSize: 12.5),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('profile_photo_save'), onPressed: _saving || _tooBig ? null : _save, child: const Text('Save')),
    ],
  );
}

// ── Highlights ──────────────────────────────────────────────────────────────

/// Opens a Highlight's stories.
Future<void> openHighlight(BuildContext context, WidgetRef ref, HighlightCard h, {bool canRemove = false}) async {
  HighlightDetail d;
  try {
    d = await ref.read(storyServiceProvider).highlight(h.id);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return;
  }
  if (!context.mounted) return;
  if (d.stories.isEmpty) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Nothing in this Highlight now.')));
    return;
  }
  final reasons = ref.read(storiesProvider).value?.reasons ?? const [];
  await showStories(
    context,
    ref,
    rings: [StoryRing(employeeId: d.employeeId, name: d.name, photo: d.photo, mine: d.mine, seen: true, stories: d.stories)],
    highlight: d.title,
    canRemove: canRemove && !d.mine,
    reasons: reasons.isEmpty ? kStoryRemoveReasons : reasons,
  );
}

/// Her Highlights as circles (hers: "New" first; hold one to edit it). Nothing for a colleague with none.
class HighlightsRow extends ConsumerWidget {
  const HighlightsRow({super.key, required this.employeeId, this.mine = false, this.padding = const EdgeInsets.symmetric(horizontal: 10)});
  final String employeeId;
  final bool mine;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(artistStoriesProvider(employeeId)).value;
    final list = page?.highlights ?? const <HighlightCard>[];
    if (page == null || (list.isEmpty && !mine)) return const SizedBox.shrink();
    return SizedBox(
      key: Key('highlights_$employeeId'),
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        children: [
          if (mine)
            _Circle(
              key: const Key('highlight_new'),
              tooltip: 'Keep stories on your Portfolio',
              avatar: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD6D1D3), width: 1.5),
                ),
                child: const Icon(Icons.add_rounded, size: 30, color: Reel.soft),
              ),
              label: 'New',
              onTap: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => const HighlightEditor(),
              ),
            ),
          for (final h in list)
            _Circle(
              key: Key('highlight_${h.id}'),
              tooltip: mine ? 'Hold to edit' : '',
              avatar: Container(
                width: 60,
                height: 60,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD6D1D3), width: 1.5),
                ),
                child: ClipOval(
                  child: h.cover.isEmpty
                      ? const ColoredBox(
                          color: Reel.tile,
                          child: Center(child: Icon(Icons.collections_bookmark_outlined, color: Reel.muted)),
                        )
                      : Image.network(
                          h.cover,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(color: Reel.tile),
                        ),
                ),
              ),
              label: h.title,
              onTap: () => openHighlight(context, ref, h, canRemove: page.canRemove),
              onLongPress: mine
                  ? () => showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) => HighlightEditor(highlight: h),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

/// A Highlight made / edited: its name, the stories in it (✕ takes one out) and her recent stories to add; Delete. [highlight] null =
/// a new one.
class HighlightEditor extends ConsumerStatefulWidget {
  const HighlightEditor({super.key, this.highlight});
  final HighlightCard? highlight;
  @override
  ConsumerState<HighlightEditor> createState() => _HighlightEditorState();
}

class _HighlightEditorState extends ConsumerState<HighlightEditor> {
  late final _title = TextEditingController(text: widget.highlight?.title ?? '');
  final _add = <String>{};
  final _drop = <String>{};
  bool _busy = false;
  String? _error;

  bool get _new => widget.highlight == null;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return setState(() => _error = 'Name the Highlight.');
    if (_new && _add.isEmpty) return setState(() => _error = 'Choose at least one story.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = ref.read(storyServiceProvider);
      if (_new) {
        await s.createHighlight(title, [..._add]);
      } else {
        await s.updateHighlight(widget.highlight!.id, title: title, add: [..._add], remove: [..._drop]);
      }
      refreshStories(ref);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Remove "${widget.highlight!.title}"?'),
        content: const Text('It leaves your Portfolio. Stories older than a day go with it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(key: const Key('highlight_delete_yes'), onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(storyServiceProvider).deleteHighlight(widget.highlight!.id);
      refreshStories(ref);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  Widget _thumb(StoryItem s, {required bool chosen, required VoidCallback onTap, required IconData mark, required String keyName}) =>
      InkWell(
        key: Key(keyName),
        onTap: _busy ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 78,
          height: 112,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: s.poster.isEmpty
                    ? const ColoredBox(color: Reel.tile)
                    : Image.network(
                        s.poster,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: Reel.tile),
                      ),
              ),
              if (chosen)
                DecoratedBox(
                  decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(8)),
                ),
              Positioned(
                right: 4,
                top: 4,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: chosen ? const Color(0xFF0095F6) : Colors.black45,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Icon(chosen ? mark : Icons.circle_outlined, size: 14, color: Colors.white),
                ),
              ),
              if (s.isVideo) const Positioned(left: 4, bottom: 4, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18)),
              Positioned(
                right: 5,
                bottom: 4,
                child: Text(
                  storyAge(s.at),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    shadows: [Shadow(blurRadius: 3)],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final archive = ref.watch(storyArchiveProvider);
    final inIt = _new ? null : ref.watch(highlightProvider(widget.highlight!.id));
    final have = {for (final s in inIt?.value?.stories ?? const <StoryItem>[]) s.id};
    final crm = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('highlight_editor'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_new ? 'New Highlight' : 'Edit Highlight', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text(
              'Highlights stay on your Portfolio after the 24 hours, until you remove them.',
              style: TextStyle(fontSize: 12, color: crm.hintColor),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('highlight_title'),
              controller: _title,
              maxLength: 24,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Name (e.g. Bridal, Hair)', border: OutlineInputBorder(), isDense: true),
            ),
            if (!_new) ...[
              const Text('In it', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              inIt!.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => AppErrorView(error: e),
                data: (d) => d.stories.isEmpty
                    ? Text('Nothing in it now.', style: TextStyle(color: crm.hintColor))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in d.stories)
                            _thumb(
                              s,
                              chosen: !_drop.contains(s.id),
                              mark: Icons.check_rounded,
                              keyName: 'highlight_in_${s.id}',
                              onTap: () => setState(() => _drop.contains(s.id) ? _drop.remove(s.id) : _drop.add(s.id)),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),
            ],
            Text(_new ? 'Choose from your stories' : 'Add from your recent stories', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            archive.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(storyArchiveProvider)),
              data: (list) {
                final free = [
                  for (final s in list)
                    if (!have.contains(s.id)) s,
                ];
                return free.isEmpty
                    ? Text(
                        list.isEmpty
                            ? 'Post a story first — your stories of the last few days show here.'
                            : 'Every recent story is in it already.',
                        key: const Key('highlight_archive_empty'),
                        style: TextStyle(color: crm.hintColor),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in free)
                            _thumb(
                              s,
                              chosen: _add.contains(s.id),
                              mark: Icons.check_rounded,
                              keyName: 'highlight_pick_${s.id}',
                              onTap: () => setState(() => _add.contains(s.id) ? _add.remove(s.id) : _add.add(s.id)),
                            ),
                        ],
                      );
              },
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const Key('highlight_error'),
                  style: const TextStyle(color: Reel.red),
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (!_new)
                  TextButton.icon(
                    key: const Key('highlight_delete'),
                    onPressed: _busy ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: Reel.red),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Remove Highlight'),
                  ),
                const Spacer(),
                TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(key: const Key('highlight_save'), onPressed: _busy ? null : _save, child: Text(_new ? 'Create' : 'Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Add to Highlight" from her story: one of her Highlights, or a new one → what was done, for a snack bar.
class AddToHighlightSheet extends ConsumerStatefulWidget {
  const AddToHighlightSheet({super.key, required this.employeeId, required this.storyId});
  final String employeeId, storyId;
  @override
  ConsumerState<AddToHighlightSheet> createState() => _AddToHighlightSheetState();
}

class _AddToHighlightSheetState extends ConsumerState<AddToHighlightSheet> {
  final _title = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _run(Future<HighlightCard> Function(StoryService s) go) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final h = await go(ref.read(storyServiceProvider));
      refreshStories(ref);
      if (mounted) Navigator.pop(context, 'Saved to "${h.title}".');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(artistStoriesProvider(widget.employeeId));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('add_to_highlight'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Add to Highlight', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            page.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => AppErrorView(error: e),
              data: (p) => Column(
                children: [
                  for (final h in p.highlights)
                    ListTile(
                      key: Key('add_to_${h.id}'),
                      enabled: !_busy,
                      contentPadding: EdgeInsets.zero,
                      leading: ClipOval(
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: h.cover.isEmpty
                              ? const ColoredBox(color: Reel.tile)
                              : Image.network(
                                  h.cover,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const ColoredBox(color: Reel.tile),
                                ),
                        ),
                      ),
                      title: Text(h.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${h.count} stor${h.count == 1 ? 'y' : 'ies'}'),
                      onTap: () => _run((s) => s.updateHighlight(h.id, add: [widget.storyId])),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('add_to_new_title'),
                    controller: _title,
                    enabled: !_busy,
                    maxLength: 24,
                    decoration: const InputDecoration(
                      labelText: 'New Highlight',
                      hintText: 'Bridal, Hair…',
                      border: OutlineInputBorder(),
                      isDense: true,
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('add_to_new'),
                  onPressed: _busy
                      ? null
                      : () => _title.text.trim().isEmpty
                            ? setState(() => _error = 'Name the Highlight.')
                            : _run((s) => s.createHighlight(_title.text, [widget.storyId])),
                  child: const Text('Create'),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Reel.red)),
              ),
          ],
        ),
      ),
    );
  }
}

/// A colleague's stories now and her Highlights — when one artist is picked (the gallery's or Other Artists' artist filter).
class ArtistStoryStrip extends ConsumerWidget {
  const ArtistStoryStrip({super.key, required this.employeeId});
  final String employeeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(artistStoriesProvider(employeeId)).value;
    if (page == null || (page.stories.isEmpty && page.highlights.isEmpty && page.photo.isEmpty)) return const SizedBox.shrink();
    final reasons = ref.watch(storiesProvider).value?.reasons ?? const [];
    final live = page.stories.isNotEmpty;
    return Container(
      key: Key('artist_story_strip_$employeeId'),
      padding: const EdgeInsets.fromLTRB(10, 8, 0, 4),
      decoration: BoxDecoration(color: Reel.pill, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          _Circle(
            key: Key('artist_story_avatar_$employeeId'),
            tooltip: live ? 'Watch her story' : '',
            avatar: StoryAvatar(
              photo: page.photo,
              name: page.name,
              ring: !live ? StoryRingLook.none : (page.seen ? StoryRingLook.seen : StoryRingLook.unseen),
            ),
            label: page.mine ? 'Your story' : _first(page.name),
            bold: live && !page.seen,
            onTap: () {
              if (live) {
                showStories(
                  context,
                  ref,
                  rings: [page.ring],
                  canRemove: page.canRemove,
                  reasons: reasons.isEmpty ? kStoryRemoveReasons : reasons,
                );
              }
            },
          ),
          Expanded(
            child: HighlightsRow(employeeId: employeeId, mine: page.mine, padding: const EdgeInsets.only(right: 8)),
          ),
        ],
      ),
    );
  }
}
