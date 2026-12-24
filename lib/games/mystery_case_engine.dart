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

  /// Weighted investigation completion: evidence 40%, links 30%,
  /// interviews 20%, and a supported suspect selection 10%.
  int get progressPercent {
    final evidence = collectedEvidence.length / evidenceIds.length * 40;
    final links = connectedLinks.length / linkRequirements.length * 30;
    final interviews = interviewedSuspects.length / interviewRequirements.length * 20;
    final conclusion = suspectId != null && interviewedSuspects.contains(suspectId) ? 10 : 0;
    return (evidence + links + interviews + conclusion).round().clamp(0, 100);
  }

  bool get allEvidenceCollected => collectedEvidence.containsAll(evidenceIds);
  bool get allInterviewsCompleted => interviewedSuspects.containsAll(interviewRequirements.keys);
  Set<String> get availableLinks => linkRequirements.entries
      .where((entry) => collectedEvidence.containsAll(entry.value))
      .map((entry) => entry.key).toSet();
  Set<String> get availableInterviews => interviewRequirements.entries
      .where((entry) => collectedEvidence.contains(entry.value))
      .map((entry) => entry.key).toSet();

  MysteryCaseEngine collectEvidence(String id) {
    if (!evidenceIds.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: {...collectedEvidence, id},
      connectedLinks: connectedLinks,
      interviewedSuspects: interviewedSuspects,
      suspectId: suspectId,
    );
  }

  MysteryCaseEngine connectEvidence(String linkId) {
    if (!availableLinks.contains(linkId)) return this;
    return MysteryCaseEngine(
      collectedEvidence: collectedEvidence,
      connectedLinks: {...connectedLinks, linkId},
      interviewedSuspects: interviewedSuspects,
      suspectId: suspectId,
    );
  }

  MysteryCaseEngine interviewSuspect(String id) {
    if (!availableInterviews.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: collectedEvidence,
      connectedLinks: connectedLinks,
      interviewedSuspects: {...interviewedSuspects, id},
      suspectId: suspectId,
    );
  }

  MysteryCaseEngine selectSuspect(String id) {
    if (!interviewedSuspects.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: collectedEvidence,
      connectedLinks: connectedLinks,
      interviewedSuspects: interviewedSuspects,
      suspectId: id,
    );
  }

  MysteryOutcome evaluate() {
    if (!allEvidenceCollected || !allInterviewsCompleted || suspectId == null ||
        !interviewedSuspects.contains(suspectId) || connectedLinks.isEmpty) {
      return MysteryOutcome.incomplete;
    }
    if (suspectId != 'archivist') return MysteryOutcome.incorrect;
    return connectedLinks.length == linkRequirements.length
        ? MysteryOutcome.correct : MysteryOutcome.partial;
  }

  Map<String, Object?> toMap() => {
    'collectedEvidence': collectedEvidence.toList(),
    'connectedLinks': connectedLinks.toList(),
    'interviewedSuspects': interviewedSuspects.toList(),
    'suspectId': suspectId,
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
        return connectedLinks.length >= 2 ? 70 : 45;
      case MysteryOutcome.incomplete:
      case MysteryOutcome.incorrect: return 0;
    }
  }
}
