import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// Files sent into the company Dropbox IN PIECES (backend controllers/portfolioUploadController.js): an artist's raw videos of her work
// day, the Creative Director's edited photos and films. A file is read as a stream — a 2 GB video is never held whole — and each piece
// goes where the last ended; a piece whose answer was lost is not sent twice (the server says where it is).

/// A file picked from the phone / computer: its name, its size, and its bytes as a stream (read once).
typedef PickedMedia = ({
  String name,
  int size,
  Stream<List<int>> Function() read,
});

/// How files are picked to send in pieces (a test puts its own here): [videosOnly] → videos; otherwise photos and videos.
final portfolioMediaPickerProvider =
    Provider<Future<List<PickedMedia>> Function({bool videosOnly})>(
      (ref) => ({bool videosOnly = false}) async {
        final r = await FilePicker.pickFiles(
          type: videosOnly ? FileType.video : FileType.media,
          allowMultiple: true,
          withReadStream: true,
        );
        if (r == null) return const [];
        return [
          for (final f in r.files)
            if (f.readStream != null)
              (name: f.name, size: f.size, read: () => f.readStream!),
        ];
      },
    );

/// A file that could not be sent, said plainly.
class UploadProblem implements Exception {
  const UploadProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

class UploadCancelled implements Exception {
  const UploadCancelled();
}

/// Sends [file] in pieces: [start] opens the upload on the server; each piece follows the last ([onProgress] 0..1); a network failure is
/// tried again ([retries]); [cancelled] stops it (the server drops it) → the server's answer to "finish".
Future<Map<String, dynamic>> sendInPieces(
  PortfolioService api, {
  required PickedMedia file,
  required Future<UploadTicket> Function() start,
  void Function(double done)? onProgress,
  bool Function()? cancelled,
  int retries = 3,
  Duration Function(int attempt)? backoff,
}) async {
  final t = await start();
  var offset = t.offset;
  Future<void> stopIfCancelled() async {
    if (cancelled?.call() ?? false) {
      try {
        await api.cancelUpload(t.id);
      } catch (_) {
        // dropped by itself later
      }
      throw const UploadCancelled();
    }
  }

  Future<void> send(Uint8List piece) async {
    for (var attempt = 0; ; attempt++) {
      await stopIfCancelled();
      try {
        offset = await api.putUploadPiece(t.id, offset, piece);
        onProgress?.call(t.size == 0 ? 1 : offset / t.size);
        return;
      } on UploadOutOfStep catch (e) {
        // the piece got there, only its answer was lost: go on from there
        if (e.offset == offset + piece.length) {
          offset = e.offset;
          onProgress?.call(offset / t.size);
          return;
        }
        throw const UploadProblem(
          'The upload got out of step. Send the file again.',
        );
      } catch (e) {
        // only the network (no answer, or the server busy) is worth another go; a refusal (wrong type, too big, not hers) is final
        if (!_worthRetry(e) || attempt + 1 >= retries) rethrow;
        await Future<void>.delayed(
          backoff?.call(attempt) ?? Duration(seconds: 1 << attempt),
        );
      }
    }
  }

  // read by hand, not `await for`: when a piece fails the file is let go WITHOUT waiting — a file stream may never answer a cancel,
  // and the failure must still reach the screen
  final reader = StreamIterator(file.read());
  try {
    var pending = BytesBuilder(copy: false);
    while (await reader.moveNext()) {
      pending.add(reader.current);
      while (pending.length >= t.chunkBytes) {
        final all = pending.takeBytes();
        await send(Uint8List.sublistView(all, 0, t.chunkBytes));
        pending = BytesBuilder(copy: false)
          ..add(Uint8List.sublistView(all, t.chunkBytes));
      }
    }
    if (pending.length > 0) await send(pending.takeBytes());
  } finally {
    reader.cancel().ignore();
  }
  if (offset != t.size) {
    throw const UploadProblem(
      'The file changed while it was being sent. Send it again.',
    );
  }
  await stopIfCancelled();
  return api.finishUpload(t.id);
}

bool _worthRetry(Object e) {
  final d = e is AppException ? e.cause : e;
  if (d is! DioException) return false;
  final status = d.response?.statusCode;
  return status == null || status == 502 || status == 503 || status == 504;
}

/// One file on its way: its name, how far it is, and how it ended.
class UploadRow {
  UploadRow(this.name, this.size);
  final String name;
  final int size;
  double done = 0;
  bool finished = false, cancelled = false;
  String? error;
  bool get busy => !finished && error == null && !cancelled;
}

String sizeText(int bytes) => bytes >= 1024 * 1024 * 1024
    ? '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB'
    : bytes >= 1024 * 1024
    ? '${(bytes / 1024 / 1024).toStringAsFixed(bytes >= 100 * 1024 * 1024 ? 0 : 1)} MB'
    : '${(bytes / 1024).ceil()} KB';

/// The files on their way, each with its bar (and ✕ to stop it while it goes).
class UploadList extends StatelessWidget {
  const UploadList({super.key, required this.rows, this.onCancel});
  final List<UploadRow> rows;
  final void Function(UploadRow row)? onCancel;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in rows.indexed)
          Padding(
            key: Key('upload_row_$i'),
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(
                  r.finished
                      ? Icons.check_circle_rounded
                      : r.error != null
                      ? Icons.error_outline_rounded
                      : r.cancelled
                      ? Icons.block_rounded
                      : Icons.cloud_upload_outlined,
                  size: 18,
                  color: r.finished
                      ? crm.success
                      : r.error != null
                      ? crm.destructive
                      : crm.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r.name} · ${sizeText(r.size)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (r.error != null)
                        Text(
                          r.error!,
                          key: Key('upload_error_$i'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: crm.destructive,
                          ),
                        )
                      else if (r.cancelled)
                        Text(
                          'Stopped',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: crm.textSecondary,
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                value: r.finished ? 1 : r.done,
                                minHeight: 4,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              r.finished
                                  ? 'Done'
                                  : '${(r.done * 100).floor()}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: crm.textSecondary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (r.busy && onCancel != null)
                  IconButton(
                    key: Key('upload_cancel_$i'),
                    tooltip: 'Stop',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onCancel!(r),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// What to show for an error while sending a file.
String uploadErrorText(Object e) =>
    e is UploadProblem ? e.message : friendlyErrorMessage(e);
