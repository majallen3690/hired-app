import 'match_models.dart';

enum CompareStatus { idle, running, done, failed }

/// One job description in a side-by-side comparison, and what happened when the resume was matched to it.
class CompareEntry {
  const CompareEntry({required this.jd, this.status = CompareStatus.idle, this.result, this.error});

  final String jd;
  final CompareStatus status;
  final MatchResult? result;
  final String? error;

  CompareEntry copyWith({CompareStatus? status, MatchResult? result, String? error}) =>
      CompareEntry(jd: jd, status: status ?? this.status, result: result ?? this.result, error: error ?? this.error);
}

const maxCompared = 3;
const minJdLength = 40;

/// The job descriptions worth sending: long enough to mean something, at most [maxCompared].
List<String> usableJds(Iterable<String> raw) =>
    [for (final s in raw) if (s.trim().length >= minJdLength) s.trim()].take(maxCompared).toList();

/// Indices of the finished entries, best match first. Ties keep the order the jobs were entered in.
List<int> rankedIndices(List<CompareEntry> entries) {
  final done = [for (var i = 0; i < entries.length; i++) if (entries[i].status == CompareStatus.done && entries[i].result != null) i];
  done.sort((a, b) {
    final byScore = entries[b].result!.overall.compareTo(entries[a].result!.overall);
    return byScore != 0 ? byScore : a.compareTo(b);
  });
  return done;
}

int? bestIndex(List<CompareEntry> entries) {
  final r = rankedIndices(entries);
  return r.isEmpty ? null : r.first;
}

String gapNote(List<CompareEntry> entries, int i) {
  final best = bestIndex(entries);
  if (best == null || entries[i].result == null) return '';
  if (i == best) return 'Best fit';
  final gap = entries[best].result!.overall - entries[i].result!.overall;
  return gap == 0 ? 'Level with the best' : '$gap points behind';
}
