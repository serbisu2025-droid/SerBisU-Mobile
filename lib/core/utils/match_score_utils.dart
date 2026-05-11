import 'package:flutter/foundation.dart';

/// Shared logic for calculating the "Match Score" (0–100) for skilled workers.
/// Based on Distance (40%), Availability (25%), Rating (25%), and Experience (10%).
class MatchScoreUtils {
  MatchScoreUtils._();

  // Weights (must sum to 1.0)
  static const double weightDistance = 0.40;
  static const double weightAvailability = 0.25;
  static const double weightRating = 0.25;
  static const double weightExperience = 0.10;
  // Match score 0-100, higher is better
  // match score for skilled workers based on distance, availability, rating, and experience

  /// Calculates the distance score (0–100). Closer is higher.

  static print(Map<String, dynamic> worker) {
    debugPrint('distanceKm: ${worker['distanceKm']}');
    debugPrint('isAvailable: ${worker['isAvailable']}');
    debugPrint('rating: ${worker['rating']}');
    debugPrint('experience: ${worker['experience']}');
  }

  static double getDistanceScore(dynamic distanceKm) {
    if (distanceKm == null) return 0.0;
    final km = distanceKm is num
        ? distanceKm.toDouble()
        : double.tryParse(distanceKm.toString());
    if (km == null || km < 0) return 0.0;

    if (km <= 1) return 100.0;
    if (km <= 5) return 100.0 - (km - 1) * 5; // 100 at 1km -> 80 at 5km
    if (km <= 10) return 80.0 - (km - 5) * 4; // 80 at 5km -> 60 at 10km
    if (km <= 20) return 60.0 - (km - 10) * 2; // 60 at 10km -> 40 at 20km
    if (km <= 50) return 40.0 - (km - 20); // 40 at 20km -> 10 at 50km
    return 10.0;
  }

  /// Calculates the availability score (0–100).
  static double getAvailabilityScore(dynamic isAvailable) {
    if (isAvailable == null) return 50.0;
    if (isAvailable is bool) return isAvailable ? 100.0 : 0.0;
    if (isAvailable is String)
      return isAvailable.toLowerCase() == 'true' ? 100.0 : 0.0;
    return 50.0;
  }

  /// Calculates the rating score (0–100). 5 stars = 100.
  static double getRatingScore(dynamic rating) {
    if (rating == null) return 0.0;
    final r =
        rating is num ? rating.toDouble() : double.tryParse(rating.toString());
    if (r == null || r < 0) return 0.0;
    return (r.clamp(0.0, 5.0) / 5.0) * 100.0;
  }

  /// Calculates the experience score (0–100).
  /// [selectedExperience] is an optional set of experience levels currently filtered by the user.
  static double getExperienceScore(Map<String, dynamic> worker,
      {Set<String>? selectedExperience}) {
    final exp =
        (worker['experience'] ?? worker['serviceInfo']?['experience'] ?? '')
            .toString()
            .trim();

    if (exp.isEmpty) return 0.0;

    // Normalize and determine base score
    final expLower = exp.toLowerCase();
    double baseScore = 0.0;
    if (expLower.contains('expert')) {
      baseScore = 100.0;
    } else if (expLower.contains('intermediate')) {
      baseScore = 75.0;
    } else if (expLower.contains('beginner')) {
      baseScore = 50.0;
    } else {
      // Fallback for non-standard text (like "3 years")
      baseScore = 20.0;
    }

    // If no specific experience filter is selected, everyone gets their level's score.
    if (selectedExperience == null || selectedExperience.isEmpty) {
      return baseScore;
    }

    // If filters ARE selected, only workers matching those levels keep their score; others get 0.
    final expNorm = exp.length > 1
        ? '${exp[0].toUpperCase()}${exp.substring(1).toLowerCase()}'
        : exp;

    final matches =
        selectedExperience.any((e) => e.toLowerCase() == expNorm.toLowerCase());
    return matches ? baseScore : 0.0;
  }

  /// Computes the final match score (0–100) and returns it.
  /// Also injects the breakdown into the worker map.
  static double computeMatchScore(Map<String, dynamic> worker,
      {Set<String>? selectedExperience}) {
    final distScore = getDistanceScore(worker['distanceKm']);
    final availScore = getAvailabilityScore(worker['isAvailable']);
    final ratScore = getRatingScore(worker['rating']);
    final expScore =
        getExperienceScore(worker, selectedExperience: selectedExperience);

    final wDist = weightDistance * distScore;
    final wAvail = weightAvailability * availScore;
    final wRating = weightRating * ratScore;
    final wExp = weightExperience * expScore;

    final total = wDist + wAvail + wRating + wExp;
    final score = total.clamp(0.0, 100.0);

    worker['matchScore'] = score;
    worker['matchScoreBreakdown'] = {
      'distance': distScore,
      'availability': availScore,
      'rating': ratScore,
      'experience': expScore,
    };

    if (kDebugMode) {
      debugPrint(
        '[MatchScore] Calculation for ${worker['name']} (${worker['id']}):\n'
        '  - Data: dist=${worker['distanceKm']}km, avail=${worker['isAvailable']}, rating=${worker['rating']}, exp=${worker['experience'] ?? worker['serviceInfo']?['experience']}\n'
        '  - Scores (0-100): dist=$distScore, avail=$availScore, rating=$ratScore, exp=$expScore\n'
        '  - Weighted: dist=${wDist.toStringAsFixed(1)}, avail=${wAvail.toStringAsFixed(1)}, rating=${wRating.toStringAsFixed(1)}, exp=${wExp.toStringAsFixed(1)}\n'
        '  => Final Match Score: ${score.toStringAsFixed(2)}',
      );
    }

    return score;
  }
}
