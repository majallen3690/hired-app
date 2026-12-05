/// A short, sourced briefing on a company, used to make the interviewer ask company-specific questions.
class BriefSource {
  const BriefSource({required this.title, required this.uri});
  final String title;
  final String uri;

  Map<String, dynamic> toJson() => {'title': title, 'uri': uri};
  factory BriefSource.fromJson(Map<String, dynamic> j) => BriefSource(title: '${j['title'] ?? ''}', uri: '${j['uri'] ?? ''}');
}

class CompanyBrief {
  const CompanyBrief({
    required this.company,
    required this.summary,
    this.interviewStyle,
    this.recent,
    this.sources = const [],
  });

  final String company;
  final String summary;
  final String? interviewStyle;

  /// Only kept when the search returned sources, so the app never presents unsourced news as recent.
  final String? recent;
  final List<BriefSource> sources;

  bool get grounded => sources.isNotEmpty;

  /// What the interviewer is told about the company.
  String get promptText => [
        summary,
        if (interviewStyle != null) 'Their interviews: $interviewStyle',
        if (recent != null) 'Recent: $recent',
      ].join(' ');

  Map<String, dynamic> toJson() => {
        'company': company,
        'summary': summary,
        'interviewStyle': interviewStyle,
        'recent': recent,
        'sources': [for (final s in sources) s.toJson()],
      };

  factory CompanyBrief.fromJson(Map<String, dynamic> j) => CompanyBrief(
        company: '${j['company'] ?? ''}',
        summary: '${j['summary'] ?? ''}',
        interviewStyle: j['interviewStyle'] as String?,
        recent: j['recent'] as String?,
        sources: [
          for (final s in (j['sources'] as List? ?? const [])) BriefSource.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
      );
}

String? _line(String raw, String label) {
  final m = RegExp('^[\\s*_#-]*$label[\\s*_]*:[\\s*_]*(.+)\$', caseSensitive: false, multiLine: true).firstMatch(raw);
  final v = m?.group(1)?.replaceAll(RegExp(r'\*+$'), '').trim();
  return (v == null || v.isEmpty) ? null : v;
}

/// Reads the model's three labelled lines. Returns null if the essential one is missing: no guessing.
CompanyBrief? parseBrief(String company, String raw, List<BriefSource> sources) {
  final summary = _line(raw, 'what they do');
  if (summary == null) return null;
  return CompanyBrief(
    company: company,
    summary: summary,
    interviewStyle: _line(raw, 'interview style'),
    recent: sources.isEmpty ? null : _line(raw, 'recent'),
    sources: sources,
  );
}
