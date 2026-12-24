/// Deterministic, data-driven rules for the first Mystery Case slice.
enum MysteryOutcome { incomplete, correct, partial, incorrect }

class MysteryCaseEngine {
  const MysteryCaseEngine({
    this.collectedEvidence = const <String>{},
    this.connectedLinks = const <String>{},
    this.interviewedSuspects = const <String>{},
    this.suspectId,
  });

  static const evidenceIds = <String>{
    'broken_glass', 'brass_key', 'burned_letter', 'hidden_box',
  };
  static const linkRequirements = <String, Set<String>>{
    'timeline': <String>{'broken_glass', 'burned_letter'},
    'access': <String>{'brass_key', 'hidden_box'},
    'trace': <String>{'broken_glass', 'hidden_box'},
  };
  static const interviewRequirements = <String, String>{
    'archivist': 'brass_key',
    'analyst': 'burned_letter',
    'guard': 'broken_glass',
  };
  static const interviewStatements = <String, String>{
    'archivist': 'امین می‌گوید کلید را پیش از پایان شیفت تحویل داده؛ اما زمان ثبت‌شده با گفته او سازگار نیست.',
    'analyst': 'لیلا تأیید می‌کند زمان درج‌شده در نامه، زمان ورود واقعی به بایگانی نیست.',
    'guard': 'سامان می‌گوید صدای شکستن جام را شنیده، اما چهره فرد حاضر را ندیده است.',
  };

  final Set<String> collectedEvidence;
  final Set<String> connectedLinks;
  final Set<String> interviewedSuspects;
  final String? suspectId;

  // Treat constructor-supplied state as untrusted: only known evidence and
  // deductions whose prerequisites are satisfied contribute to progression.
  Set<String> get _validEvidence => collectedEvidence.intersection(evidenceIds);
  Set<String> get _validLinks => connectedLinks
      .where((id) => linkRequirements.containsKey(id) &&
          _validEvidence.containsAll(linkRequirements[id]!))
      .toSet();
  Set<String> get _validInterviews => interviewedSuspects
      .where((id) => interviewRequirements.containsKey(id) &&
          _validEvidence.contains(interviewRequirements[id]!))
      .toSet();

  /// Weighted investigation completion: evidence 40%, links 30%,
  /// interviews 20%, and a supported suspect selection 10%.
  int get progressPercent {
    final evidence = _validEvidence.length / evidenceIds.length * 40;
    final links = _validLinks.length / linkRequirements.length * 30;
    final interviews = _validInterviews.length / interviewRequirements.length * 20;
    final conclusion = suspectId != null && _validInterviews.contains(suspectId) ? 10 : 0;
    return (evidence + links + interviews + conclusion).round().clamp(0, 100);
  }

  bool get allEvidenceCollected => _validEvidence.length == evidenceIds.length;
  bool get allInterviewsCompleted => _validInterviews.length == interviewRequirements.length;
  Set<String> get availableLinks => linkRequirements.entries
      .where((entry) => _validEvidence.containsAll(entry.value))
      .map((entry) => entry.key).toSet();
  Set<String> get availableInterviews => interviewRequirements.entries
      .where((entry) => _validEvidence.contains(entry.value))
      .map((entry) => entry.key).toSet();

  MysteryCaseEngine collectEvidence(String id) {
    if (!evidenceIds.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: {..._validEvidence, id},
      connectedLinks: _validLinks,
      interviewedSuspects: _validInterviews,
      suspectId: suspectId != null && _validInterviews.contains(suspectId)
          ? suspectId : null,
    );
  }

  MysteryCaseEngine connectEvidence(String linkId) {
    if (!availableLinks.contains(linkId)) return this;
    return MysteryCaseEngine(
      collectedEvidence: _validEvidence,
      connectedLinks: {..._validLinks, linkId},
      interviewedSuspects: _validInterviews,
      suspectId: suspectId != null && _validInterviews.contains(suspectId)
          ? suspectId : null,
    );
  }

  MysteryCaseEngine interviewSuspect(String id) {
    if (!availableInterviews.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: _validEvidence,
      connectedLinks: _validLinks,
      interviewedSuspects: {..._validInterviews, id},
      suspectId: suspectId != null && _validInterviews.contains(suspectId)
          ? suspectId : null,
    );
  }

  MysteryCaseEngine selectSuspect(String id) {
    if (!_validInterviews.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: _validEvidence,
      connectedLinks: _validLinks,
      interviewedSuspects: _validInterviews,
      suspectId: id,
    );
  }

  MysteryOutcome evaluate() {
    if (!allEvidenceCollected || !allInterviewsCompleted || suspectId == null ||
        !_validInterviews.contains(suspectId) || _validLinks.isEmpty) {
      return MysteryOutcome.incomplete;
    }
    if (suspectId != 'archivist') return MysteryOutcome.incorrect;
    return _validLinks.length == linkRequirements.length
        ? MysteryOutcome.correct : MysteryOutcome.partial;
  }

  Map<String, Object?> toMap() => {
    'collectedEvidence': _validEvidence.toList(),
    'connectedLinks': _validLinks.toList(),
    'interviewedSuspects': _validInterviews.toList(),
    'suspectId': suspectId != null && _validInterviews.contains(suspectId)
        ? suspectId : null,
  };

  factory MysteryCaseEngine.fromMap(Map<String, dynamic> map) {
    Set<String> readSet(String key, Set<String> allowed) {
      final value = map[key];
      if (value is! List) return <String>{};
      return value.whereType<String>().where(allowed.contains).toSet();
    }

    final evidence = readSet('collectedEvidence', evidenceIds);
    final links = readSet('connectedLinks', linkRequirements.keys.toSet())
        .where((id) => evidence.containsAll(linkRequirements[id]!))
        .toSet();
    final interviews = readSet(
      'interviewedSuspects', interviewRequirements.keys.toSet(),
    ).where((id) => evidence.contains(interviewRequirements[id])).toSet();
    final selected = map['suspectId'];
    return MysteryCaseEngine(
      collectedEvidence: evidence,
      connectedLinks: links,
      interviewedSuspects: interviews,
      suspectId: selected is String && interviews.contains(selected)
          ? selected
          : null,
    );
  }

  int get outcomeScore {
    switch (evaluate()) {
      case MysteryOutcome.correct: return 100;
      case MysteryOutcome.partial:
        // Reward a stronger deduction when multiple evidence links support
        // the correct suspect, while keeping a single-link solve meaningful.
        return _validLinks.length >= 2 ? 70 : 45;
      case MysteryOutcome.incomplete:
      case MysteryOutcome.incorrect: return 0;
    }
  }
}
