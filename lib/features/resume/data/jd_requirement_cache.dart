import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;

import '../domain/match_models.dart';
import '../domain/match_stability.dart';

/// A small keyed cache kept in one JSON file: computed once, then answered from the file, oldest dropped first.
class JsonCache<T> {
  JsonCache({
    required Future<File> Function() locate,
    required this.fromJson,
    required this.toJson,
    this.maxEntries = 40,
  }) : _locate = locate;

  final Future<File> Function() _locate;
  final T Function(Map<String, dynamic>) fromJson;
  final Map<String, dynamic> Function(T) toJson;
  final int maxEntries;

  String? _loadedPath;
  Map<String, Map<String, dynamic>> _loaded = {};
  final _pending = <String, Future<T>>{};

  Future<(File, Map<String, Map<String, dynamic>>)> _all() async {
    final file = await _locate();
    // Demo mode switches the data folder; each folder has its own cache.
    if (_loadedPath == file.path) return (file, _loaded);
    var map = <String, Map<String, dynamic>>{};
    try {
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        map = {for (final e in j.entries) e.key: e.value as Map<String, dynamic>};
      }
    } catch (e) {
      // A damaged file only costs one extra call per entry; it must never block a match.
      debugPrint('Ignoring the cache ${file.path}: $e');
    }
    _loadedPath = file.path;
    _loaded = map;
    return (file, map);
  }

  Future<T> get(String key, Future<T> Function() compute) async {
    final (file, all) = await _all();
    final hit = all[key];
    if (hit != null) {
      try {
        return fromJson(hit);
      } catch (e) {
        debugPrint('Dropping an unreadable cache entry: $e');
        all.remove(key);
      }
    }
    // Two callers asking at once (the compare screen) share one call.
    final running = _pending[key];
    if (running != null) return running;
    final future = compute();
    _pending[key] = future;
    try {
      final value = await future;
      all[key] = toJson(value);
      while (all.length > maxEntries) {
        all.remove(all.keys.first);
      }
      try {
        await file.parent.create(recursive: true);
        await file.writeAsString(jsonEncode(all), flush: true);
      } catch (e) {
        debugPrint('Could not save the cache ${file.path}: $e');
      }
      return value;
    } finally {
      _pending.remove(key);
    }
  }
}

/// Each job description's requirement list, read once and kept on the device, so every resume (and every rerun)
/// is measured against the same list.
class JdRequirementCache {
  JdRequirementCache({required Future<File> Function() locate})
      : _cache = JsonCache(locate: locate, fromJson: JdRequirements.fromJson, toJson: (r) => r.toJson());

  /// A cache that always uses [file]; for tests and the variance probe.
  JdRequirementCache.file(File file) : this(locate: () async => file);

  final JsonCache<JdRequirements> _cache;

  Future<JdRequirements> get(String jd, Future<JdRequirements> Function() extract) => _cache.get(jdKey(jd), extract);
}

/// The full result for one resume and one job. Scoring exactly the same pair again returns the same result: a
/// second call could only add noise, never information. Any edit to the resume or the job is a new pair.
class MatchResultCache {
  MatchResultCache({required Future<File> Function() locate})
      : _cache = JsonCache(locate: locate, fromJson: MatchResult.fromJson, toJson: (r) => r.toJson(), maxEntries: 20);

  MatchResultCache.file(File file) : this(locate: () async => file);

  final JsonCache<MatchResult> _cache;

  static String keyFor(Map<String, dynamic> resume, String jd, String model) =>
      '${jdKey(jsonEncode(resume))}-${jdKey(jd)}-$model';

  Future<MatchResult> get(Map<String, dynamic> resume, String jd, String model, Future<MatchResult> Function() score) =>
      _cache.get(keyFor(resume, jd, model), score);
}
