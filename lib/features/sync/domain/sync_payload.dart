import '../../reader/domain/annotation.dart';
import '../../reader/domain/locator.dart';

/// Portable JSON state document synced per book across serverless backends.
class BookSyncPayload {
  const BookSyncPayload({
    required this.bookId,
    required this.updatedAt,
    this.progress,
    this.annotations = const [],
  });

  final String bookId;
  final DateTime updatedAt;
  final ReaderLocator? progress;
  final List<ReaderAnnotation> annotations;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'bookId': bookId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        if (progress != null) 'progress': progress!.toJson(),
        'annotations': annotations
            .map(
              (a) => {
                'id': a.id,
                'kind': a.kind.name,
                'locator': a.locator.toJson(),
                if (a.note != null) 'note': a.note,
                if (a.colorArgb != null) 'colorArgb': a.colorArgb,
                'createdAt': a.createdAt.toUtc().toIso8601String(),
                'updatedAt': a.updatedAt.toUtc().toIso8601String(),
                if (a.deletedAt != null)
                  'deletedAt': a.deletedAt!.toUtc().toIso8601String(),
              },
            )
            .toList(growable: false),
      };

  factory BookSyncPayload.fromJson(Map<String, dynamic> json) {
    final bookId = json['bookId'] as String? ?? '';
    final rawProgress = json['progress'] as Map<String, dynamic>?;
    final rawAnnotations = (json['annotations'] as List<dynamic>?) ?? const [];

    return BookSyncPayload(
      bookId: bookId,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      progress:
          rawProgress != null ? ReaderLocator.fromJson(rawProgress) : null,
      annotations: rawAnnotations
          .whereType<Map<String, dynamic>>()
          .map((a) {
            final locMap = (a['locator'] as Map<String, dynamic>?) ?? const {};
            return ReaderAnnotation(
              id: a['id'] as String? ?? '',
              bookId: bookId,
              kind: AnnotationKind.values.byName(
                a['kind'] as String? ?? AnnotationKind.highlight.name,
              ),
              locator: ReaderLocator.fromJson(locMap),
              note: a['note'] as String?,
              colorArgb: a['colorArgb'] as int?,
              createdAt:
                  DateTime.tryParse(a['createdAt'] as String? ?? '')?.toUtc() ??
                      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
              updatedAt:
                  DateTime.tryParse(a['updatedAt'] as String? ?? '')?.toUtc() ??
                      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
              deletedAt: DateTime.tryParse(a['deletedAt'] as String? ?? '')
                  ?.toUtc(),
            );
          })
          .where((a) => a.id.isNotEmpty)
          .toList(growable: false),
    );
  }

  /// Last-Write-Wins merge across progress and tombstoned annotations.
  static BookSyncPayload merge(BookSyncPayload local, BookSyncPayload remote) {
    final mergedProgress = _pickNewerProgress(local.progress, remote.progress);

    final byId = <String, ReaderAnnotation>{
      for (final a in local.annotations) a.id: a,
    };
    for (final rem in remote.annotations) {
      final cur = byId[rem.id];
      if (cur == null || rem.updatedAt.isAfter(cur.updatedAt)) {
        byId[rem.id] = rem;
      }
    }

    final latest = local.updatedAt.isAfter(remote.updatedAt)
        ? local.updatedAt
        : remote.updatedAt;

    return BookSyncPayload(
      bookId: local.bookId,
      updatedAt: latest,
      progress: mergedProgress,
      annotations: byId.values.toList(growable: false),
    );
  }

  static ReaderLocator? _pickNewerProgress(
    ReaderLocator? a,
    ReaderLocator? b,
  ) {
    if (a == null) return b;
    if (b == null) return a;
    if (b.updatedAt.isAfter(a.updatedAt)) return b;
    if (a.updatedAt.isAfter(b.updatedAt)) return a;
    return b.totalProgression > a.totalProgression ? b : a;
  }
}
