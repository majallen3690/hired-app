import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Gemini answers kept on the device, keyed by the exact request. Gemini varies a little even at temperature 0, so
/// without this the same interview, intro or photo could score a few points apart on a second look. Any change to the
/// input is a different key and a fresh call.
class AiAnswerStore {
  AiAnswerStore({required Future<File> Function() locate, this.maxEntries = 200}) : _locate = locate;

  AiAnswerStore.file(File file) : this(locate: () async => file);

  final Future<File> Function() _locate;
  final int maxEntries;
  String? _path;
  Map<String, String> _all = {};

  Future<(File, Map<String, String>)> _load() async {
    final file = await _locate();
    if (_path == file.path) return (file, _all);
    var map = <String, String>{};
    try {
      if (await file.exists()) {
        map = (jsonDecode(await file.readAsString()) as Map<String, dynamic>).cast<String, String>();
      }
    } catch (e) {
      debugPrint('Ignoring the answer store ${file.path}: $e');
    }
    _path = file.path;
    _all = map;
    return (file, map);
  }

  Future<String?> read(String key) async => (await _load()).$2[key];

  Future<void> write(String key, String answer) async {
    final (file, all) = await _load();
    all.remove(key);
    all[key] = answer;
    while (all.length > maxEntries) {
      all.remove(all.keys.first);
    }
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(all), flush: true);
    } catch (e) {
      debugPrint('Could not save the answer store ${file.path}: $e');
    }
  }

  Future<void> forget(String key) async => (await _load()).$2.remove(key);
}

/// The store [generateStructured] uses; null (tests, the demo forge, the variance probe) means always call Gemini.
AiAnswerStore? aiAnswers;

int _fnv(int h, int unit) => ((h ^ unit) * 0x01000193) & 0xFFFFFFFF;

/// Two independent 32-bit hashes of everything that shapes the answer, so unrelated requests never share a key.
String requestKey({
  required String model,
  required String system,
  required List<Part> parts,
  required Schema schema,
  required double temperature,
}) {
  var a = 0x811c9dc5, b = 0x01234567;
  void add(Iterable<int> units) {
    for (final u in units) {
      a = _fnv(a, u);
      b = _fnv(b, u ^ 0x5a);
    }
    a = _fnv(a, 0);
    b = _fnv(b, 0);
  }

  add(model.codeUnits);
  add(system.codeUnits);
  add(jsonEncode(schema.toJson()).codeUnits);
  add('$temperature'.codeUnits);
  for (final p in parts) {
    if (p is TextPart) {
      add(p.text.codeUnits);
    } else if (p is InlineDataPart) {
      add(p.mimeType.codeUnits);
      add(p.bytes);
    } else {
      add('$p'.codeUnits);
    }
  }
  return '${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}';
}
