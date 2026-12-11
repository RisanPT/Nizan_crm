import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_viewer.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

// THE STORIES TAB of the Artist Gallery — the Creative Director's and admin's only (the user, 2026-12-11: "when they upload the story
// that story in creative director role gallery"). Every story an artist posts shows here at once and STAYS after its 24 hours, for
// good (its file kept in the company Dropbox). One still up is taken down (she is told why); one past its 24 hours the CD may delete
// (its file and her Highlight too). Opening one here counts no view.

/// Is the Stories tab open on the Artist Gallery (instead of the works)?
final storyLibraryOpenProvider = NotifierProvider<StoryLibraryOpen, bool>(StoryLibraryOpen.new);

class StoryLibraryOpen extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool open) => state = open;
}

/// The "Stories" pill beside All / Instagram / Dropbox.
class StoryLibraryPill extends ConsumerWidget {
  const StoryLibraryPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ReelPill(
    key: const Key('gallery_source_stories'),
    icon: Icons.amp_stories_outlined,
    label: 'Stories',
    selected: ref.watch(storyLibraryOpenProvider),
    onTap: () => ref.read(storyLibraryOpenProvider.notifier).set(true),
  );
}

String _month(String v) {
  final d = DateTime.tryParse('$v-01');
  return d == null ? v : DateFormat('MMM yyyy').format(d);
}

String _when(DateTime? at) => at == null ? '' : DateFormat('d MMM yyyy, h:mm a').format(at);

/// The Stories tab: its filters, every story (three across, newest first), the pages.
class StoryLibraryView extends ConsumerWidget {
  const StoryLibraryView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(storyLibraryQueryProvider);
    final lib = ref.watch(storyLibraryProvider);
    void set(StoryLibraryQuery next) => ref.read(storyLibraryQueryProvider.notifier).set(next);
    final facets = lib.value;
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 935), child: child),
      ),
    );

    return Column(
      key: const Key('story_library'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        padded(
          Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Drop(
                key: const Key('story_library_artist'),
                value: q.artist,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Every artist')),
                  for (final a in facets?.artists ?? const <({String employeeId, String name, int count})>[])
                    DropdownMenuItem(value: a.employeeId, child: Text('${a.name} · ${a.count}')),
                  if (q.artist.isNotEmpty && !(facets?.artists ?? const []).any((a) => a.employeeId == q.artist))
                    DropdownMenuItem(value: q.artist, child: const Text('This artist')),
                ],
                onChanged: (v) => set(q.copyWith(artist: v ?? '')),
              ),
              _Drop(
                key: const Key('story_library_type'),
                value: q.type,
                items: const [
                  DropdownMenuItem(value: '', child: Text('Photos and videos')),
                  DropdownMenuItem(value: 'photo', child: Text('Photos')),
                  DropdownMenuItem(value: 'video', child: Text('Videos')),
                ],
                onChanged: (v) => set(q.copyWith(type: v ?? '')),
              ),
              _Drop(
                key: const Key('story_library_month'),
                value: q.month,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Any month')),
                  for (final m in facets?.months ?? const <({String value, int count})>[])
                    DropdownMenuItem(value: m.value, child: Text('${_month(m.value)} · ${m.count}')),
                  if (q.month.isNotEmpty && !(facets?.months ?? const []).any((m) => m.value == q.month))
                    DropdownMenuItem(value: q.month, child: Text(_month(q.month))),
                ],
                onChanged: (v) => set(q.copyWith(month: v ?? '')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        padded(
          const Text(
            'Every story the artists post — it stays here after its 24 hours, its file kept in Dropbox. Only the Creative Director and '
            'admin see this tab.',
            style: TextStyle(fontSize: 12, color: Reel.muted),
          ),
        ),
        const SizedBox(height: 12),
        lib.when(
          skipLoadingOnRefresh: true,
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => padded(AppErrorView(error: e, onRetry: () => ref.invalidate(storyLibraryProvider))),
          data: (p) => p.stories.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    q.params.isEmpty
                        ? 'No stories yet. When an artist posts a story it shows here — and stays after its 24 hours.'
                        : 'No stories with these filters.',
                    key: const Key('story_library_empty'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Reel.muted),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    padded(
                      Text(
                        '${p.total} stor${p.total == 1 ? 'y' : 'ies'}',
                        key: const Key('story_library_total'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Reel.muted),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FeedGrid(
                      children: [for (final s in p.stories) _StoryTile(story: s, lib: p)],
                    ),
                    const SizedBox(height: 12),
                    if (p.page > 1 || p.hasMore)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            key: const Key('story_library_prev'),
                            onPressed: p.page > 1 ? () => set(q.copyWith(page: q.page - 1)) : null,
                            icon: const Icon(Icons.chevron_left),
                            label: const Text('Newer'),
                          ),
                          Text('Page ${p.page}', style: const TextStyle(color: Reel.muted)),
                          TextButton.icon(
                            key: const Key('story_library_next'),
                            onPressed: p.hasMore ? () => set(q.copyWith(page: q.page + 1)) : null,
                            icon: const Icon(Icons.chevron_right),
                            label: const Text('Older'),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// A filter as a pill (as the gallery's).
class _Drop extends StatelessWidget {
  const _Drop({super.key, required this.value, required this.items, required this.onChanged});
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 3, 8, 3),
    decoration: const ShapeDecoration(color: Reel.pill, shape: StadiumBorder()),
    child: DropdownButton<String>(
      value: value,
      isDense: true,
      underline: const SizedBox.shrink(),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      iconEnabledColor: Reel.soft,
      style: const TextStyle(color: Reel.soft, fontSize: 13, fontWeight: FontWeight.w600),
      items: items,
      onChanged: onChanged,
    ),
  );
}

class _StoryTile extends ConsumerWidget {
  const _StoryTile({required this.story, required this.lib});
  final LibraryStory story;
  final StoryLibrary lib;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = story;
    final at = s.story.at;
    return FeedTile(
      key: Key('story_library_${s.id}'),
      picture: s.story.poster,
      video: s.story.isVideo,
      byline: s.name,
      showName: true,
      badge: s.live ? 'Live' : (at == null ? null : DateFormat('d MMM').format(at)),
      badgeColor: s.live ? Reel.red : Reel.muted,
      onTap: () => openLibraryStory(context, ref, s, lib: lib),
      menu: [
        (label: 'Details', icon: Icons.info_outline_rounded, onTap: () => showLibraryStoryDetails(context, ref, s, lib: lib)),
        if (s.live && s.employeeId != lib.me)
          (label: 'Take down…', icon: Icons.block_rounded, onTap: () => takeDownLibraryStory(context, ref, s, lib: lib))
        else if (!s.live || s.employeeId == lib.me)
          (label: 'Delete', icon: Icons.delete_outline_rounded, onTap: () => deleteLibraryStory(context, ref, s)),
      ],
    );
  }
}

/// Plays [s] (as the stories play — no view is counted from here); one still up may be taken down from there.
Future<void> openLibraryStory(BuildContext context, WidgetRef ref, LibraryStory s, {required StoryLibrary lib}) => showStories(
  context,
  ref,
  rings: [
    StoryRing(employeeId: s.employeeId, name: s.name, photo: s.photo, seen: true, stories: [s.story]),
  ],
  canRemove: s.live && s.employeeId != lib.me,
  reasons: lib.reasons,
  // past its 24 hours: the day it was posted, not "12d"
  highlight: s.live || s.story.at == null ? '' : DateFormat('d MMM yyyy').format(s.story.at!),
);

/// Who posted it, when, how many saw it, its Highlights, where its file is in Dropbox — and what the CD may do with it.
Future<void> showLibraryStoryDetails(BuildContext context, WidgetRef ref, LibraryStory s, {required StoryLibrary lib}) {
  final hers = s.employeeId == lib.me;
  Widget row(String label, Widget value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Reel.muted, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: value),
      ],
    ),
  );
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('story_library_details'),
      title: Text(s.story.isVideo ? 'Video story' : 'Photo story'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row('Artist', Text(s.name.isEmpty ? '—' : s.name)),
              row('Posted', Text(_when(s.story.at))),
              row(
                'Status',
                Text(
                  s.live ? 'Up now — until ${_when(s.story.expiresAt)}' : 'Past its 24 hours — kept here',
                  key: const Key('story_library_status'),
                ),
              ),
              if (s.story.caption.isNotEmpty) row('Caption', Text(s.story.caption)),
              row('Seen by', Text('${s.views} ${s.views == 1 ? 'person' : 'people'}')),
              if (s.inHighlight) row('Highlights', const Text('In her Highlights')),
              if (s.dropboxPath.isNotEmpty)
                row(
                  'Dropbox',
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SelectableText(s.dropboxPath, key: const Key('story_library_path'), style: const TextStyle(fontSize: 12.5)),
                      ),
                      IconButton(
                        key: const Key('story_library_copy'),
                        tooltip: 'Copy',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: s.dropboxPath));
                          if (c.mounted) ScaffoldMessenger.maybeOf(c)?.showSnackBar(const SnackBar(content: Text('Dropbox path copied.')));
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (s.live && !hers)
          TextButton(
            key: const Key('story_library_take_down'),
            onPressed: () {
              Navigator.pop(c);
              takeDownLibraryStory(context, ref, s, lib: lib);
            },
            style: TextButton.styleFrom(foregroundColor: Reel.red),
            child: const Text('Take down…'),
          )
        else
          TextButton(
            key: const Key('story_library_delete'),
            onPressed: () {
              Navigator.pop(c);
              deleteLibraryStory(context, ref, s);
            },
            style: TextButton.styleFrom(foregroundColor: Reel.red),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () {
            Navigator.pop(c);
            openLibraryStory(context, ref, s, lib: lib);
          },
          child: const Text('Open'),
        ),
        FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
      ],
    ),
  );
}

/// The stories read again after a change — through the app's providers, so it holds even when the tile is rebuilt under a dialog.
void _changed(ProviderContainer p) {
  p.invalidate(storyLibraryProvider);
  p.invalidate(storiesProvider);
  p.invalidate(artistStoriesProvider);
  p.invalidate(highlightProvider);
  p.invalidate(storyArchiveProvider);
}

void _failed(ScaffoldMessengerState? messenger, Object e) =>
    messenger?.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e)), backgroundColor: Reel.redInk));

/// One still up for its 24 hours: taken down with a reason (she is told why).
Future<void> takeDownLibraryStory(BuildContext context, WidgetRef ref, LibraryStory s, {required StoryLibrary lib}) async {
  final who = s.name.split(' ').first;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final p = ProviderScope.containerOf(context, listen: false);
  final r = await showDialog<({String reason, String note})>(
    context: context,
    builder: (_) => TakeDownDialog(reasons: lib.reasons, who: who),
  );
  if (r == null) return;
  try {
    await p.read(storyServiceProvider).remove(s.id, reason: r.reason, note: r.note);
    messenger?.showSnackBar(SnackBar(key: const Key('story_library_taken_down'), content: Text('Taken down — $who is told why.')));
    _changed(p);
  } catch (e) {
    _failed(messenger, e);
  }
}

/// One past its 24 hours (or her own): deleted for good — its file in Dropbox and her Highlight too. Confirmed first.
Future<void> deleteLibraryStory(BuildContext context, WidgetRef ref, LibraryStory s) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final p = ProviderScope.containerOf(context, listen: false);
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete this story for good?'),
      content: Text(
        [
          'It is deleted from the Stories tab and its file from Dropbox.',
          if (s.inHighlight) 'It also leaves ${s.name.isEmpty ? 'her' : '${s.name.split(' ').first}\'s'} Highlights.',
          'This cannot be undone.',
        ].join(' '),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
        FilledButton(
          key: const Key('story_library_delete_yes'),
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(backgroundColor: Reel.red),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (yes != true) return;
  try {
    await p.read(storyServiceProvider).deleteFromLibrary(s.id);
    messenger?.showSnackBar(const SnackBar(key: Key('story_library_deleted'), content: Text('The story is deleted.')));
    _changed(p);
  } catch (e) {
    _failed(messenger, e);
  }
}
