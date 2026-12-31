import 'package:flutter/foundation.dart';

import 'cloud_sync.dart';
import 'round_book.dart';

/// One line of the table.
class ContestRow {
  const ContestRow(this.name, this.score, this.hull, {this.me = false});
  final String name;
  final int score, hull;
  final bool me;
}

/// The table of a round (server/src/contest.mjs): the best ten, and where
/// one's own best stands.
class ContestTable {
  const ContestTable(this.rows, {this.place = 0, this.count = 0});
  final List<ContestRow> rows;
  final int place, count;

  static ContestTable of(Map<String, dynamic> raw) {
    int whole(dynamic v) => v is num ? v.toInt() : 0;
    return ContestTable(
      [
        for (final r in raw['top'] is List ? raw['top'] as List : const [])
          if (r is Map)
            ContestRow(
              '${r['name']}',
              whole(r['score']),
              whole(r['hull']).clamp(0, 2),
              me: r['me'] == true,
            ),
      ],
      place: whole(raw['place']),
      count: whole(raw['count']),
    );
  }
}

/// Tells the server one's best and brings the table back. Sending the same
/// best twice changes nothing, so a flight that ended without a connection is
/// simply sent the next time anybody looks.
class Contest extends ChangeNotifier {
  Contest(this.online);
  final CloudSync? online;
  ContestTable? table;
  bool asking = false, failed = false, _gone = false;

  bool get signedIn => online?.signedIn == true;

  Future<void> ask(RoundBook book) async {
    final sync = online;
    if (sync == null || asking) return;
    asking = true;
    failed = false;
    _tell();
    try {
      table = ContestTable.of(
        // without a name one may look, not enter
        sync.signedIn && book.best > 0
            ? await sync.api.post('contest/submit', {
                'kind': book.kind,
                'round': book.round,
                'score': book.best,
                'seconds': book.seconds,
                'hull': book.hull,
              })
            : await sync.api.post('contest/board', {'kind': book.kind}),
      );
    } catch (_) {
      failed = true;
    }
    asking = false;
    _tell();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
