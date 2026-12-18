import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../boot.dart';
import '../config/ai_config.dart';
import 'answer_store.dart';

/// Structured Gemini call: JSON mime type + response schema, validated by [parse], one retry on failure.
/// Never parses free text. A thrown [AiException] carries a message that is safe to show the user.
class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

Future<T> generateStructured<T>({
  required String model,
  required String system,
  required List<Part> parts,
  required Schema schema,
  required T Function(Map<String, dynamic> json) parse,
  double temperature = 0.2,
  bool allowFallback = true,
  void Function(String model)? onModel,
}) async {
  // Every caller catches only AiException, so anything else would leave its screen spinning for ever.
  try {
    await firebaseReady;
  } catch (e) {
    debugPrint('Firebase did not start: $e');
    throw AiException('The AI could not start. Check your internet and restart the app.');
  }
  final GenerativeModel m;
  try {
    m = FirebaseAI.googleAI().generativeModel(
      model: model,
      systemInstruction: Content.system(system),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: schema,
        temperature: temperature,
      ),
    );
  } catch (e) {
    debugPrint('Gemini model could not be created ($model): $e');
    throw AiException('The AI could not start. Check your internet and restart the app.');
  }

  // The same request already answered: show that answer again instead of asking for a slightly different one.
  final store = aiAnswers;
  final key = store == null
      ? null
      : requestKey(model: model, system: system, parts: parts, schema: schema, temperature: temperature);
  if (store != null && key != null) {
    final hit = await store.read(key);
    if (hit != null) {
      try {
        final out = parse(jsonDecode(hit) as Map<String, dynamic>);
        onModel?.call(model);
        return out;
      } catch (e) {
        debugPrint('Dropping a stored answer that no longer parses: $e');
        await store.forget(key);
      }
    }
  }

  Object? lastError;
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final extra = attempt == 0
          ? <Part>[]
          : <Part>[TextPart('Previous output was invalid ($lastError). Return valid JSON.')];
      final res = await m.generateContent([
        Content.multi([...parts, ...extra]),
      ]);
      final text = res.text;
      if (text == null || text.isEmpty) throw const FormatException('empty response');
      final out = parse(jsonDecode(text) as Map<String, dynamic>);
      if (store != null && key != null) await store.write(key, text);
      onModel?.call(model);
      return out;
    } on FormatException catch (e) {
      lastError = e;
    } on TypeError catch (e) {
      lastError = e;
    } on FirebaseAIException catch (e) {
      // The user sees the friendly line; a developer needs the real reason (quota, App Check, retired model).
      debugPrint('Gemini request failed ($model): ${e.message}');
      final next = allowFallback ? quotaFallback(model, e.message) : null;
      if (next == null) throw AiException(_friendly(e.message));
      debugPrint('Falling back to $next');
      return generateStructured(
        model: next,
        system: system,
        parts: parts,
        schema: schema,
        parse: parse,
        temperature: temperature,
        allowFallback: false,
        onModel: onModel,
      );
    } on AiException {
      rethrow;
    } catch (e) {
      // A dropped connection or platform error that is not a FirebaseAIException.
      debugPrint('Gemini request failed unexpectedly ($model): $e');
      throw AiException(_friendly('$e'));
    }
  }
  debugPrint('Gemini answer rejected twice ($model): $lastError');
  throw AiException('The AI returned an unreadable answer twice. Try again.');
}

bool _isQuota(String r) => r.contains('quota') || r.contains('429') || r.contains('rate');

bool _isBusy(String r) => r.contains('overloaded') || r.contains('503');

/// The model to retry with when [model] cannot answer right now, or null: its free daily quota is used up (20 `flash`
/// requests a day per project, measured 2026-12-18) or Google's servers are busy. `flash-lite` has its own quota.
String? quotaFallback(String model, String raw) {
  final r = raw.toLowerCase();
  return model == AiConfig.textModel && (_isQuota(r) || _isBusy(r)) ? AiConfig.fastModel : null;
}

/// The model to record as scoredBy: null when [used] is the usual text model, else the backup that answered.
String? backupModel(String used) => used == AiConfig.textModel ? null : used;

String _friendly(String raw) {
  final r = raw.toLowerCase();
  if (_isQuota(r)) {
    return 'The free AI quota is used up for now. Try again in a minute.';
  }
  // A 503 or "overloaded" is Google's servers being busy, not the user's connection: waiting is the fix.
  if (_isBusy(r)) {
    return 'Google\'s AI is busy right now. Try again in a minute.';
  }
  if (r.contains('api has not been used') || r.contains('not enabled') || r.contains('permission')) {
    return 'Firebase AI Logic is not switched on for this project yet.';
  }
  if (r.contains('network') || r.contains('unavailable') || r.contains('socket')) {
    return 'No connection. Check your internet and try again.';
  }
  return 'The AI request failed. Try again.';
}

/// The same plain-language reason [generateStructured] shows, for other Gemini calls.
String friendlyAiMessage(String raw) => _friendly(raw);
