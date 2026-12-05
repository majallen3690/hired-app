// Helpers for turning rewrites back into the resume and getting it ready to export.

Map<String, dynamic> _copy(Map<String, dynamic> r) => {
      ...r,
      for (final key in ['experience', 'projects'])
        key: [
          for (final item in (r[key] as List? ?? const []))
            {
              ...Map<String, dynamic>.from(item as Map),
              'bullets': [for (final b in ((item)['bullets'] as List? ?? const [])) '$b'],
            },
        ],
    };

/// A copy of [resume] with the first bullet equal to [original] replaced by [replacement]. The input is not changed.
Map<String, dynamic> replaceBullet(Map<String, dynamic> resume, String original, String replacement) {
  final out = _copy(resume);
  for (final key in ['experience', 'projects']) {
    for (final item in out[key] as List) {
      final bullets = (item as Map<String, dynamic>)['bullets'] as List;
      final i = bullets.indexOf(original);
      if (i >= 0) {
        bullets[i] = replacement;
        return out;
      }
    }
  }
  return out;
}

final _placeholder = RegExp(r'\[[^\]]+\]');

/// How many `[X%]` style blanks are left in the bullets. They must be filled with real numbers before sending.
int placeholderCount(Map<String, dynamic> resume) {
  var n = 0;
  for (final key in ['experience', 'projects']) {
    for (final item in (resume[key] as List? ?? const [])) {
      for (final b in ((item as Map)['bullets'] as List? ?? const [])) {
        n += _placeholder.allMatches('$b').length;
      }
    }
  }
  return n;
}

/// The standard PDF fonts only cover Latin-1, so common typographic characters are swapped for plain ones and anything
/// else outside Latin-1 is dropped rather than printed as a box.
String pdfSafe(String text) {
  const swaps = {
    '₹': 'Rs. ',
    '–': '-',
    '—': '-',
    '‘': "'",
    '’': "'",
    '“': '"',
    '”': '"',
    '•': '-',
    '…': '...',
    ' ': ' ',
  };
  final b = StringBuffer();
  for (final r in text.runes) {
    final ch = String.fromCharCode(r);
    if (swaps.containsKey(ch)) {
      b.write(swaps[ch]);
    } else if (r <= 0xFF) {
      b.write(ch);
    }
  }
  return b.toString();
}
