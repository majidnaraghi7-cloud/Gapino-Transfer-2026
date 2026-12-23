/// Pure investigation rules for Mystery Case. UI and persistence can evolve
/// independently while case outcomes remain deterministic and testable.
enum MysteryOutcome { incomplete, correct, partial, incorrect }

class MysteryCaseEngine {
  const MysteryCaseEngine({
    this.collectedEvidence = const <String>{},
    this.connectedLinks = const <String>{},
    this.suspectId,
  });

  static const evidenceIds = <String>{
    'broken_glass',
    'brass_key',
    'burned_letter',
    'hidden_box',
  };

  static const linkRequirements = <String, Set<String>>{
    'timeline': <String>{'broken_glass', 'burned_letter'},
    'access': <String>{'brass_key', 'hidden_box'},
    'trace': <String>{'broken_glass', 'hidden_box'},
  };

  final Set<String> collectedEvidence;
  final Set<String> connectedLinks;
  final String? suspectId;

  bool get allEvidenceCollected =>
      collectedEvidence.containsAll(evidenceIds);

  Set<String> get availableLinks => linkRequirements.entries
      .where((entry) => collectedEvidence.containsAll(entry.value))
      .map((entry) => entry.key)
      .toSet();

  MysteryCaseEngine collectEvidence(String id) {
    if (!evidenceIds.contains(id)) return this;
    return MysteryCaseEngine(
      collectedEvidence: {...collectedEvidence, id},
      connectedLinks: connectedLinks,
      suspectId: suspectId,
    );
  }

  MysteryCaseEngine connectEvidence(String linkId) {
    if (!availableLinks.contains(linkId)) return this;
    return MysteryCaseEngine(
      collectedEvidence: collectedEvidence,
      connectedLinks: {...connectedLinks, linkId},
      suspectId: suspectId,
    );
  }

  MysteryCaseEngine selectSuspect(String id) => MysteryCaseEngine(
        collectedEvidence: collectedEvidence,
        connectedLinks: connectedLinks,
        suspectId: id,
      );

  MysteryOutcome evaluate() {
    if (!allEvidenceCollected || suspectId == null ||
        connectedLinks.isEmpty) {
      return MysteryOutcome.incomplete;
    }
    if (suspectId != 'archivist') return MysteryOutcome.incorrect;
    if (connectedLinks.length == linkRequirements.length) {
      return MysteryOutcome.correct;
    }
    return MysteryOutcome.partial;
  }

  int get outcomeScore {
    switch (evaluate()) {
      case MysteryOutcome.correct:
        return 100;
      case MysteryOutcome.partial:
        return 45;
      case MysteryOutcome.incomplete:
      case MysteryOutcome.incorrect:
        return 0;
    }
  }
}
