import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/utils/rupees.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_board.dart' show displayImageUrl;

// The small pieces the Celebrities and Vendors tabs share, and the shoot's Vendors list (Crew & Logistics).

Color celebrityStatusColor(String s) => switch (s) {
      'active' => Mkt.good,
      'in_talks' => Mkt.warn,
      'prospect' => Mkt.blue,
      'do_not_contact' => Mkt.bad,
      _ => Mkt.grey,
    };

/// ₹25,000 — '' for no amount.
String inrOrEmpty(int? v) => v == null ? '' : rupees(v.toDouble());

/// 12.4K / 1.2M followers.
String followersText(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n % 1000000 == 0 ? 0 : 1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
  return '$n';
}

/// An Instagram handle ('@name') or a link → the page's link; a phone → tel:; an email → mailto:.
Uri? instagramUri(String v) {
  final t = v.trim();
  if (t.isEmpty) return null;
  if (t.startsWith('http')) return Uri.tryParse(t);
  return Uri.parse('https://instagram.com/${Uri.encodeComponent(t.replaceFirst('@', ''))}');
}

Uri? phoneUri(String v) {
  final digits = v.replaceAll(RegExp(r'[^\d+]'), '');
  return digits.isEmpty ? null : Uri(scheme: 'tel', path: digits);
}

Uri? emailUri(String v) => v.trim().isEmpty ? null : Uri(scheme: 'mailto', path: v.trim());

Future<void> openContactUri(Uri? u) async {
  if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
}

/// A dialog on a wide screen, a bottom sheet on a phone (the shoot form's way).
Future<T?> showContactForm<T>(BuildContext context, Widget form) {
  if (MediaQuery.sizeOf(context).width >= 760) {
    return showDialog<T>(context: context, builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: form)));
  }
  return showModalBottomSheet<T>(context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true, builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: form));
}

/// Their photo (a link), else their initials.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({super.key, required this.name, this.photoUrl = '', this.size = 38});
  final String name, photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = MktAvatar(name, size: size);
    if (photoUrl.isEmpty) return fallback;
    return ClipOval(child: Image.network(displayImageUrl(photoUrl), width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback, loadingBuilder: (_, child, p) => p == null ? child : fallback));
  }
}

/// 0–5 stars; with [onChanged] each star can be tapped (the same star again = no rating).
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.onChanged, this.size = 14});
  final int rating;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          onChanged == null
              ? Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= rating ? Mkt.warn : Mkt.grey)
              : InkWell(
                  key: Key('rating_$i'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onChanged!(i == rating ? 0 : i),
                  child: Padding(padding: const EdgeInsets.all(2), child: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= rating ? Mkt.warn : Mkt.grey)),
                ),
      ]);
}

/// One fact on a celebrity's or a vendor's page: an icon, what it is, the value (tappable when it opens something).
class ContactFact extends StatelessWidget {
  const ContactFact({super.key, required this.icon, required this.label, required this.value, this.onTap});
  final IconData icon;
  final String label, value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 15, color: Mkt.inkSoft),
        const SizedBox(width: 8),
        SizedBox(width: 92, child: Text(label, style: mktText(11.5, color: Mkt.inkSoft))),
        Expanded(child: Text(value, style: mktText(12.5, weight: FontWeight.w600, color: onTap == null ? Mkt.ink : Mkt.primary))),
      ]),
    );
    return onTap == null ? body : InkWell(borderRadius: BorderRadius.circular(6), onTap: onTap, child: body);
  }
}

/// A section heading on a page: the title and an optional action on the right.
class ContactSection extends StatelessWidget {
  const ContactSection({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(children: [Expanded(child: Text(title, style: mktText(13, weight: FontWeight.w800))), if (trailing != null) Flexible(child: Align(alignment: Alignment.centerRight, child: trailing))]),
      );
}

/// Shoot → Crew & Logistics: the vendors hired for it, what each does, the amount agreed, and the total.
class ShootVendorsList extends StatelessWidget {
  const ShootVendorsList({super.key, required this.detail});
  final ShootDetail detail;

  @override
  Widget build(BuildContext context) {
    final lines = detail.vendors;
    return Column(key: const Key('pf_vendors'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Vendors', style: mktText(12.5, weight: FontWeight.w800))),
        if (detail.vendorTotal > 0) Text('Agreed ${rupees(detail.vendorTotal.toDouble())}', key: const Key('pf_vendor_total'), style: mktText(12, weight: FontWeight.w800, color: Mkt.primary)),
      ]),
      if (lines.isEmpty)
        Padding(padding: const EdgeInsets.only(top: 4), child: Text('No vendors on this shoot — add photographers, jewellery, costume and others in Edit plan.', style: mktText(11.5, color: Mkt.inkSoft)))
      else
        for (final v in lines)
          Padding(
            key: Key('pf_vendor_${v.vendorId}_${v.service}'),
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(width: 28, height: 28, decoration: BoxDecoration(color: Mkt.tint(Mkt.teal), shape: BoxShape.circle), child: const Icon(Icons.storefront_outlined, size: 15, color: Mkt.teal)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.archived ? '${v.name} (archived)' : v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700)),
                  Text([v.typeLabel, if (v.service.isNotEmpty) v.service, if (v.contactName.isNotEmpty) v.contactName].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
                ]),
              ),
              if (v.phone.isNotEmpty) IconButton(tooltip: 'Call ${v.phone}', visualDensity: VisualDensity.compact, onPressed: () => openContactUri(phoneUri(v.phone)), icon: const Icon(Icons.call_outlined, size: 17, color: Mkt.primary)),
              Text(v.amount == null ? '—' : rupees(v.amount!.toDouble()), style: mktText(12, weight: FontWeight.w800)),
            ]),
          ),
    ]);
  }
}
