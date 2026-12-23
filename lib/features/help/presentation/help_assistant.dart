import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/features/help/controllers/help_chat_controller.dart';
import 'package:nizan_crm/features/help/services/help_service.dart';

const _kWide = 700.0;
const _kBotName = 'Team N';

/// Floating help button shown on every signed-in screen; opens the Team N chat.
///
/// It is a slim tab hugging the RIGHT EDGE — in the page's side margin, not over its content — instead of a big round button over the
/// bottom-right corner, where pages keep their main action buttons (Save, Convert…). It can be dragged up or down the edge (and remembers
/// where it was left), so it can always be moved off whatever it is next to. Tapping it, the "Need help?" nudge and the chat itself work
/// exactly as before.
class HelpAssistantOverlay extends ConsumerStatefulWidget {
  final Widget child;

  /// No tab (and no "Need help?") over this screen — the artist's Reels, where only the video and its menu show.
  final bool hidden;
  const HelpAssistantOverlay({super.key, required this.child, this.hidden = false});

  @override
  ConsumerState<HelpAssistantOverlay> createState() =>
      _HelpAssistantOverlayState();
}

class _HelpAssistantOverlayState extends ConsumerState<HelpAssistantOverlay>
    with SingleTickerProviderStateMixin {
  // The "Need help?" nudge shows once per app run, then stays out of the way.
  static bool _nudged = false;

  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();
  bool _showNudge = false;
  Timer? _showTimer;
  Timer? _hideTimer;

  // The tab's place on the edge, 0 (top) to 1 (bottom) of the room it may move in; kept between visits.
  static const _kPrefKey = 'help.assistant.edge';
  static const _kTabW = 26.0;
  static const _kTabH = 64.0;
  static const _kHitW = 44.0; // a finger-sized target around the slim tab
  static const _kDefaultPlace = 0.7;
  // On a phone (2026-12-03, "it covers the buttons on the right"): slimmer, and at first just above the bottom bar, where pages
  // keep the least; while the page scrolls it slides off the edge (a sliver stays) and comes back once the scrolling stops.
  static const _kPhoneTabW = 20.0;
  static const _kPhoneHitW = 32.0;
  static const _kPhoneDefaultPlace = 1.0;
  static const _kTuckedSliver = 5.0;
  // Phones only (narrower than 600; 2026-12-18): the lowest place keeps clear of a page's floating button (＋, Save: 56 high, 16
  // above the bottom bar), and the "Need help?" nudge shows for 5 s and goes at the first touch on the page.
  static const _kPhoneClearOfButtons = 176.0;
  static const _kPhoneNudgeFor = Duration(seconds: 5);
  static const _kUntuckAfter = Duration(milliseconds: 1200);
  /// null until a place is stored or the tab is dragged: then the default for the screen's width.
  double? _place;
  bool _tucked = false;
  Timer? _untuckTimer;

  Future<void> _restorePlace() async {
    try {
      final v = (await SharedPreferences.getInstance()).getDouble(_kPrefKey);
      if (v != null && mounted) setState(() => _place = v.clamp(0.0, 1.0));
    } catch (_) {
      // no stored place (or no storage): the default is fine
    }
  }

  Future<void> _savePlace() async {
    try {
      final place = _place;
      if (place != null) await (await SharedPreferences.getInstance()).setDouble(_kPrefKey, place);
    } catch (_) {
      // not remembered this time; nothing else depends on it
    }
  }

  @override
  void initState() {
    super.initState();
    _restorePlace();
    if (!_nudged) {
      _showTimer = Timer(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        _nudged = true;
        setState(() => _showNudge = true);
        _hideTimer = Timer(context.isPhone ? _kPhoneNudgeFor : const Duration(seconds: 10), () {
          if (mounted) setState(() => _showNudge = false);
        });
      });
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _hideTimer?.cancel();
    _untuckTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  /// On a phone, the page scrolling (up or down — not a row sliding sideways) tucks the tab off the edge; it comes back a moment
  /// after the scrolling stops.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || MediaQuery.sizeOf(context).width >= _kWide) return false;
    if (n is ScrollEndNotification) {
      _untuckTimer?.cancel();
      _untuckTimer = Timer(_kUntuckAfter, () {
        if (mounted) setState(() => _tucked = false);
      });
    } else if (n is ScrollUpdateNotification && (n.scrollDelta ?? 0) != 0) {
      _untuckTimer?.cancel();
      if (!_tucked || _showNudge) {
        setState(() {
          _tucked = true;
          _showNudge = false;
        });
      }
    }
    return false;
  }

  /// On a phone the nudge goes at the first touch on the page, so it never sits over a button someone is about to press.
  void _onPageTouch(PointerDownEvent _) {
    if (_showNudge && context.isPhone) setState(() => _showNudge = false);
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < _kWide;
    final phone = context.isPhone;
    final cs = Theme.of(context).colorScheme;
    final tabW = narrow ? _kPhoneTabW : _kTabW;
    final hitW = narrow ? _kPhoneHitW : _kHitW;
    final place = _place ?? (narrow ? _kPhoneDefaultPlace : _kDefaultPlace);
    final tucked = narrow && _tucked;
    return Stack(
      children: [
        Listener(
          onPointerDown: _onPageTouch,
          child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
        ),
        if (!widget.hidden)
          Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              // Room to move: below the top bar, above the mobile bottom navigation bar.
              const minTop = 72.0;
              final maxTop = math.max(minTop, box.maxHeight - _kTabH - (phone ? _kPhoneClearOfButtons : narrow ? 104 : 24));
              final top = minTop + place * (maxTop - minTop);
              return Stack(
                children: [
                  Positioned(
                    right: 0,
                    top: top,
                    // tucked: only a sliver of it shows, and taps go to the page beneath
                    child: IgnorePointer(
                      ignoring: tucked,
                      child: AnimatedSlide(
                        key: const Key('helpTabSlide'),
                        offset: Offset(tucked ? (tabW - _kTuckedSliver) / hitW : 0, 0),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          switchInCurve: Curves.easeOutBack,
                          transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0.3, 0), end: Offset.zero).animate(a),
                              child: c,
                            ),
                          ),
                          child: _showNudge
                              ? GestureDetector(
                                  key: const ValueKey('nudge'),
                                  onTap: () {
                                    setState(() => _showNudge = false);
                                    _open(context);
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
                                    decoration: BoxDecoration(
                                      color: cs.surface,
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, 4))],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('👋 Need help? Ask Team N', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                        const SizedBox(width: 4),
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => setState(() => _showNudge = false),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Icon(Icons.close, size: 14, color: cs.onSurfaceVariant),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(key: ValueKey('none')),
                        ),
                        Tooltip(
                          message: 'Ask $_kBotName',
                          child: Semantics(
                            button: true,
                            label: 'Ask $_kBotName',
                            child: GestureDetector(
                              key: const Key('helpTab'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _open(context),
                              // slide it along the edge to move it off whatever it is next to
                              onVerticalDragUpdate: (d) {
                                if (maxTop <= minTop) return;
                                setState(() => _place = (place + d.delta.dy / (maxTop - minTop)).clamp(0.0, 1.0));
                              },
                              onVerticalDragEnd: (_) => _savePlace(),
                              child: SizedBox(
                                width: hitW,
                                height: _kTabH,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: AnimatedBuilder(
                                    animation: _pulse,
                                    builder: (_, child) {
                                      // a soft glow that draws the eye without taking more room
                                      final glow = 0.5 - 0.5 * math.cos(2 * math.pi * _pulse.value);
                                      return Container(
                                        width: tabW,
                                        height: _kTabH,
                                        decoration: BoxDecoration(
                                          gradient: _brandGradient(cs),
                                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                                          boxShadow: [
                                            BoxShadow(color: cs.primary.withValues(alpha: 0.22 + 0.2 * glow), blurRadius: 8 + 8 * glow, offset: const Offset(-2, 2)),
                                          ],
                                        ),
                                        child: child,
                                      );
                                    },
                                    child: Center(child: _NMark(size: narrow ? 13 : 16, onDark: true)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context) {
    final router = GoRouter.of(context);
    if (MediaQuery.sizeOf(context).width < _kWide) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.92,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: HelpChatPanel(router: router),
          ),
        ),
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Close chat',
        barrierColor: Colors.black12,
        transitionDuration: const Duration(milliseconds: 220),
        transitionBuilder: (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.05), end: Offset.zero)
                .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
        pageBuilder: (_, _, _) => Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              elevation: 24,
              shadowColor: Colors.black54,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                  width: math.min(430, MediaQuery.sizeOf(context).width - 40),
                  height: math.min(640, MediaQuery.sizeOf(context).height - 40),
                  child: HelpChatPanel(router: router)),
            ),
          ),
        ),
      );
    }
  }
}

LinearGradient _brandGradient(ColorScheme cs) => LinearGradient(
      colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.6)!],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

/// The bot icon used on the button, header and message avatars.
class _NMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const _NMark({required this.size, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Icon(Icons.smart_toy_rounded,
        size: size * 1.1, color: onDark ? cs.onPrimary : cs.primary);
  }
}

class HelpChatPanel extends ConsumerStatefulWidget {
  final GoRouter router;
  const HelpChatPanel({super.key, required this.router});

  @override
  ConsumerState<HelpChatPanel> createState() => _HelpChatPanelState();
}

class _HelpChatPanelState extends ConsumerState<HelpChatPanel> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  static const _suggestions = [
    (Icons.request_quote_outlined, 'Create a quote', 'How do I create a quote?'),
    (Icons.chat_outlined, 'Invoice on WhatsApp', 'How do I send an invoice on WhatsApp?'),
    (Icons.flag_outlined, 'Report & Goals', 'Where is Report & Goals?'),
    (Icons.event_available_outlined, 'Leave', 'How do I apply for leave?'),
  ];

  @override
  void initState() {
    super.initState();
    _scrollDown(jump: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final q = (preset ?? _controller.text).trim();
    if (q.isEmpty) return;
    _controller.clear();
    final f = ref.read(helpChatProvider.notifier).send(q);
    _scrollDown();
    await f;
    if (mounted) _scrollDown();
  }

  void _scrollDown({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent + 300;
      if (jump) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      } else {
        _scroll.animateTo(end,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _openLink(HelpLink l) {
    final route = l.route;
    if (route == null) return;
    Navigator.of(context).pop();
    widget.router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(helpChatProvider);
    final cs = Theme.of(context).colorScheme;
    ref.listen(helpChatProvider, (_, _) => _scrollDown());
    return Material(
      color: cs.surface,
      child: Column(
        children: [
          _header(cs, chat),
          Expanded(
            child: chat.messages.isEmpty
                ? _welcome(cs)
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                    children: [
                      for (final m in chat.messages) _message(m, cs),
                      if (chat.busy) _typing(cs),
                    ],
                  ),
          ),
          _composer(cs, chat.busy),
        ],
      ),
    );
  }

  Widget _header(ColorScheme cs, HelpChatState chat) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                shape: BoxShape.circle, gradient: _brandGradient(cs)),
            child: const Center(child: _NMark(size: 20, onDark: true)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(_kBotName,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Row(
                  children: [
                    Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                            color: Color(0xFF22C55E), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text('AI Assistant · always here',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (chat.messages.isNotEmpty)
            IconButton(
              tooltip: 'New chat',
              icon: const Icon(Icons.add_comment_outlined),
              onPressed: chat.busy
                  ? null
                  : () => ref.read(helpChatProvider.notifier).clear(),
            ),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _welcome(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      children: [
        Text('Hi, I\'m $_kBotName',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
        const SizedBox(height: 6),
        Text(
            'Ask me anything about Team N CRM or chat with me. I can guide you through features, explain how things work, and open the right screen for you.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.45)),
        const SizedBox(height: 22),
        LayoutBuilder(builder: (context, box) {
          final cardW = (box.maxWidth - 10) / 2;
          return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final s in _suggestions)
              SizedBox(
                width: cardW,
                child: Material(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _send(s.$3),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(s.$1, color: cs.primary),
                          const SizedBox(height: 10),
                          Text(s.$2,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13.5)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
        }),
        const SizedBox(height: 18),
        Text('I can answer questions and guide you through the app. Client data privacy is always protected.',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
      ],
    );
  }

  Widget _typing(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: cs.primary),
          ),
          const SizedBox(width: 10),
          Text('Thinking…', style: TextStyle(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _message(HelpMsg m, ColorScheme cs) {
    if (m.user) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(top: 10, bottom: 4, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(20)),
          child: Text(m.text,
              style: TextStyle(color: cs.onPrimaryContainer, height: 1.35)),
        ),
      );
    }
    final links = m.links.where((l) => l.route != null).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2, right: 10),
            decoration: BoxDecoration(
                shape: BoxShape.circle, gradient: _brandGradient(cs)),
            child: const Center(child: _NMark(size: 15, onDark: true)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MarkdownBody(
                  data: m.text,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(color: cs.onSurface, height: 1.5),
                    listBullet: TextStyle(color: cs.onSurface),
                    strong: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final l in links) _linkCard(l, cs),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _linkCard(HelpLink l, ColorScheme cs) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openLink(l),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (l.menuPath.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(l.menuPath,
                            style: TextStyle(
                                fontSize: 12, color: cs.onSurfaceVariant)),
                      ),
                    if (l.inPage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('💡 ${l.inPage}',
                            style: TextStyle(
                                fontSize: 12,
                                color: cs.primary,
                                fontWeight: FontWeight.w500)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                    color: cs.primary, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Open',
                        style: TextStyle(
                            color: cs.onPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5)),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded,
                        size: 15, color: cs.onPrimary),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer(ColorScheme cs, bool busy) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  maxLength: 400,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Ask or chat with Team N…',
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
              IconButton.filled(
                onPressed: busy ? null : _send,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
