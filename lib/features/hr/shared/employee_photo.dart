import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// Every employee's photo (the user, 2026-12-21: "in HRMS staff management needed add photos in every employee and the inner screen
// show the image as big"). HR adds, changes or removes it in the employee form (Add / Edit staff) and on the employee's page, which
// shows it big and opens it full screen. The file goes to Cloudinary through POST /upload (as HR's photos always have); its address
// is saved as Employee.profileImage, the photo every screen shows.

/// A photo picked from the device: its name and bytes.
typedef EmployeePhotoPick = ({String name, Uint8List bytes});

/// Picks a photo from the gallery (a test puts its own here) → null when HR backs out.
final employeePhotoPickerProvider =
    Provider<Future<EmployeePhotoPick?> Function()>((ref) {
      final picker = ImagePicker();
      return () async {
        final x = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
        );
        if (x == null) return null;
        return (name: x.name, bytes: await x.readAsBytes());
      };
    });

/// Picks a photo and sends it to Cloudinary → its address (null = HR backed out). Throws when the upload fails.
Future<String?> pickAndUploadEmployeePhoto(WidgetRef ref) async {
  final pick = await ref.read(employeePhotoPickerProvider)();
  if (pick == null) return null;
  final res = await ref
      .read(dioProvider)
      .post(
        '/upload',
        data: FormData.fromMap({
          'image': MultipartFile.fromBytes(pick.bytes, filename: pick.name),
        }),
      );
  final data = res.data;
  final url = data is Map ? (data['url']?.toString() ?? '') : '';
  if (url.isEmpty) {
    throw Exception('The photo could not be uploaded — try again.');
  }
  return url;
}

/// The first letter of [name] (what shows when there is no photo).
String employeeInitial(String name) =>
    name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

/// An employee's photo as a rounded square of [size] — her initial when there is none (or it does not load). [onTap]: open it.
class EmployeePhoto extends StatelessWidget {
  const EmployeePhoto({
    super.key,
    required this.url,
    required this.name,
    required this.size,
    this.color,
    this.onTap,
  });

  final String url;
  final String name;
  final double size;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final tint = color ?? crm.primary;
    final radius = BorderRadius.circular(size * 0.12);
    Widget initial() => Center(
      child: Text(
        employeeInitial(name),
        style: TextStyle(
          color: tint,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.4,
        ),
      ),
    );
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.1),
        borderRadius: radius,
        border: Border.all(color: crm.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? initial()
          : Image.network(
              url,
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorBuilder: (_, _, _) => initial(),
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
            ),
    );
    if (onTap == null) return box;
    return Semantics(
      button: true,
      label: 'Open $name\'s photo',
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(borderRadius: radius, onTap: onTap, child: box),
      ),
    );
  }
}

/// Opens [url] full screen (pinch or scroll to zoom); Close or the back button shuts it.
Future<void> showEmployeePhotoViewer(
  BuildContext context, {
  required String url,
  required String name,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (ctx) => Dialog.fullscreen(
      key: const Key('employee_photo_viewer'),
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              // as big as the screen allows, the whole photo (never cut)
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
                child: SizedBox.expand(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Center(
                      child: Text(
                        'The photo could not be loaded.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Asks before the photo is taken off → true: take it off.
Future<bool> confirmRemoveEmployeePhoto(
  BuildContext context,
  String name,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Remove photo?'),
      content: Text('$name\'s initial will show instead of the photo.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  return ok == true;
}

/// The photo in the employee form (Add / Edit staff): the photo, "Add photo" / "Change photo" and "Remove". The photo is uploaded at
/// once; [onChanged] gets its address ('' = removed), saved with the rest of the form.
class EmployeePhotoField extends ConsumerStatefulWidget {
  const EmployeePhotoField({
    super.key,
    required this.url,
    required this.name,
    required this.onChanged,
  });

  final String url;
  final String name;
  final ValueChanged<String> onChanged;

  @override
  ConsumerState<EmployeePhotoField> createState() => _EmployeePhotoFieldState();
}

class _EmployeePhotoFieldState extends ConsumerState<EmployeePhotoField> {
  bool _uploading = false;

  Future<void> _pick() async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUploadEmployeePhoto(ref);
      if (url != null) widget.onChanged(url);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final has = widget.url.isNotEmpty;
    return Row(
      key: const Key('employee_photo_field'),
      children: [
        EmployeePhoto(
          url: widget.url,
          name: widget.name,
          size: 88,
          onTap: has
              ? () => showEmployeePhotoViewer(
                  context,
                  url: widget.url,
                  name: widget.name,
                )
              : null,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Photo',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: crm.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Shown on the staff list, the employee\'s page and across the app.',
                style: TextStyle(fontSize: 12, color: crm.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_uploading)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: _pick,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(has ? 'Change photo' : 'Add photo'),
                    ),
                  if (has && !_uploading)
                    TextButton(
                      onPressed: () => widget.onChanged(''),
                      child: const Text('Remove'),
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
