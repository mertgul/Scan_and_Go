class StringSimilarity {
  static double calculateDiceSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    if (s1.length < 2 || s2.length < 2) {
      return (s1.contains(s2) || s2.contains(s1)) ? 0.5 : 0.0;
    }

    final s1Pairs = _getBigrams(s1);
    final s2Pairs = _getBigrams(s2);
    final s2PairsCopy = List<String>.from(s2Pairs);

    int intersection = 0;
    for (var pair in s1Pairs) {
      if (s2PairsCopy.remove(pair)) {
        intersection++;
      }
    }

    return (2.0 * intersection) / (s1Pairs.length + s2Pairs.length);
  }

  static List<String> _getBigrams(String str) {
    final bigrams = <String>[];
    for (int i = 0; i < str.length - 1; i++) {
      bigrams.add(str.substring(i, i + 2));
    }
    return bigrams;
  }
}
