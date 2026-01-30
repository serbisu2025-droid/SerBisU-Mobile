import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Immutable snapshot of the current filter options. Used to persist and restore
/// filter state when reopening the filter screen.
class SearchFilterState {
  final bool sortByNearby;
  final bool availableOnly;

  /// Minimum star rating: 0 = Any, 1–5 = at least that many stars.
  final int minRating;
  final Set<String> selectedExperience;

  SearchFilterState({
    this.sortByNearby = false,
    this.availableOnly = false,
    this.minRating = 0,
    Set<String>? selectedExperience,
  }) : selectedExperience = Set<String>.from(selectedExperience ?? const {});

  SearchFilterState copyWith({
    bool? sortByNearby,
    bool? availableOnly,
    int? minRating,
    Set<String>? selectedExperience,
  }) {
    return SearchFilterState(
      sortByNearby: sortByNearby ?? this.sortByNearby,
      availableOnly: availableOnly ?? this.availableOnly,
      minRating: minRating ?? this.minRating,
      selectedExperience: selectedExperience ?? this.selectedExperience,
    );
  }
}

/// Filter types for Skilled Worker search:
/// 1. Nearby (sort by km, ascending)
/// 2. Availability (true/false)
/// 3. Ratings (stars 1–5)
/// 4. Experience Level (beginner, intermediate, expert)
class SearchFilterScreen extends StatefulWidget {
  final List<Map<String, dynamic>> workers;
  final void Function(
          List<Map<String, dynamic>> filtered, SearchFilterState state)
      onApplyFilters;

  /// When true, builds as a dropdown-style bottom sheet instead of full screen.
  final bool isDropdown;

  /// Last applied filter state; when set, the screen opens with these values.
  final SearchFilterState? initialFilterState;

  const SearchFilterScreen({
    super.key,
    required this.workers,
    required this.onApplyFilters,
    this.isDropdown = false,
    this.initialFilterState,
  });

  @override
  State<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

/// Shows the filter UI as a dropdown-style bottom sheet. Pass [initialFilterState]
/// to restore the last applied filters.
void showSearchFilterDropdown(
  BuildContext context, {
  required List<Map<String, dynamic>> workers,
  required void Function(
          List<Map<String, dynamic>> filtered, SearchFilterState state)
      onApplyFilters,
  SearchFilterState? initialFilterState,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SearchFilterScreen(
      workers: workers,
      initialFilterState: initialFilterState,
      onApplyFilters: (filtered, state) {
        onApplyFilters(filtered, state);
        Navigator.of(sheetContext).pop();
      },
      isDropdown: true,
    ),
  );
}

class _SearchFilterScreenState extends State<SearchFilterScreen> {
  // 1. Nearby: sort by distance (km, ascending)
  late bool _sortByNearby;

  // 2. Availability: Any | Available only
  late bool _availableOnly;

  // 3. Ratings: minimum stars (0 = Any, 1–5 = at least that many)
  late int _minRating;

  // 4. Experience Level: multi-select
  late Set<String> _selectedExperience;

  static const List<String> _experienceLevels = [
    'Beginner',
    'Intermediate',
    'Expert',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFilterState;
    _sortByNearby = initial?.sortByNearby ?? false;
    _availableOnly = initial?.availableOnly ?? false;
    _minRating = initial?.minRating ?? 0;
    _selectedExperience =
        Set<String>.from(initial?.selectedExperience ?? const {});
  }

  /// Weights for match score (must sum to 1.0). Prioritizes distance and availability for homeowners.
  static const double _weightDistance = 0.40;
  static const double _weightAvailability = 0.25;
  static const double _weightRating = 0.25;
  static const double _weightExperience = 0.10;

  /// Distance score 0–100: closer = higher. null/unknown = 0 (no bonus).
  /// Curve rewards very close workers (≤1 km = 100) and decays by band.
  double _getDistanceScore(dynamic distanceKm) {
    if (distanceKm == null) {
      if (kDebugMode) debugPrint('[MatchScore] distanceKm is null — using 0 (unknown distance)');
      return 0.0;
    }
    final km = distanceKm is num ? distanceKm.toDouble() : double.tryParse(distanceKm.toString());
    if (km == null || km < 0) {
      if (kDebugMode) debugPrint('[MatchScore] distanceKm invalid ($distanceKm) — using 0');
      return 0.0;
    }
    if (km <= 1) return 100.0;
    if (km <= 5) return 100.0 - (km - 1) * 5;  // 100 at 1km -> 80 at 5km
    if (km <= 10) return 80.0 - (km - 5) * 4;   // 80 at 5km -> 60 at 10km
    if (km <= 20) return 60.0 - (km - 10) * 2;  // 60 at 10km -> 40 at 20km
    if (km <= 50) return 40.0 - (km - 20);       // 40 at 20km -> 10 at 50km
    return 10.0;
  }

  /// Availability score: 100 if available, 0 otherwise.
  double _getAvailabilityScore(dynamic isAvailable) {
    if (isAvailable == null) return 50.0;
    if (isAvailable is bool) return isAvailable ? 100.0 : 0.0;
    if (isAvailable is String) return isAvailable.toLowerCase() == 'true' ? 100.0 : 0.0;
    return 50.0;
  }

  /// Rating score 0–100: 5 stars = 100, 0 = 0.
  double _getRatingScore(dynamic rating) {
    if (rating == null) return 0.0;
    final r = rating is num ? rating.toDouble() : double.tryParse(rating.toString());
    if (r == null || r < 0) return 0.0;
    return (r.clamp(0.0, 5.0) / 5.0) * 100.0;
  }

  /// Experience score: 100 if matches any selected, else 0.
  double _getExperienceScore(Map<String, dynamic> w, Set<String> selected) {
    if (selected.isEmpty) return 100.0;
    final exp = (w['experience'] ?? w['serviceInfo']?['experience'] ?? '')
        .toString()
        .trim();
    if (exp.isEmpty) return 0.0;
    final expNorm = exp.length > 1
        ? '${exp[0].toUpperCase()}${exp.substring(1).toLowerCase()}'
        : exp;
    final matches = selected.any((e) => e.toLowerCase() == expNorm.toLowerCase());
    return matches ? 100.0 : 0.0;
  }

  /// Compute overall match score 0–100 and store in worker; returns score for sorting.
  double _computeMatchScore(Map<String, dynamic> w) {
    final distanceScore = _getDistanceScore(w['distanceKm']);
    final availabilityScore = _getAvailabilityScore(w['isAvailable']);
    final ratingScore = _getRatingScore(w['rating']);
    final experienceScore = _getExperienceScore(w, _selectedExperience);

    final total = _weightDistance * distanceScore +
        _weightAvailability * availabilityScore +
        _weightRating * ratingScore +
        _weightExperience * experienceScore;
    final score = total.clamp(0.0, 100.0);

    w['matchScore'] = score;
    w['matchScoreBreakdown'] = {
      'distance': distanceScore,
      'availability': availabilityScore,
      'rating': ratingScore,
      'experience': experienceScore,
    };

    if (kDebugMode) {
      debugPrint(
        '[MatchScore] ${w['name']} (${w['id']}): '
        'total=${score.toStringAsFixed(1)} '
        '(distance=${distanceScore.toStringAsFixed(0)}, '
        'avail=${availabilityScore.toStringAsFixed(0)}, '
        'rating=${ratingScore.toStringAsFixed(0)}, '
        'exp=${experienceScore.toStringAsFixed(0)})',
      );
    }
    return score;
  }

  void _applyFilters() {
    List<Map<String, dynamic>> list = List.from(widget.workers);

    if (kDebugMode) {
      debugPrint('[MatchScore] === Applying filters (input: ${list.length} workers) ===');
      debugPrint('[MatchScore] Options: nearby=$_sortByNearby, availableOnly=$_availableOnly, minRating=$_minRating, experience=$_selectedExperience');
    }

    // 2. Availability
    if (_availableOnly) {
      final before = list.length;
      list = list.where((w) {
        final v = w['isAvailable'];
        if (v is bool) return v;
        if (v is String) return v.toLowerCase() == 'true';
        return true;
      }).toList();
      if (kDebugMode) debugPrint('[MatchScore] After availability filter: $before -> ${list.length}');
    }

    // 3. Ratings (minRating 1–5 = minimum stars)
    if (_minRating > 0) {
      final before = list.length;
      list = list.where((w) {
        final r = w['rating'];
        final numRating = r is num
            ? r.toDouble()
            : double.tryParse(r?.toString() ?? '0') ?? 0;
        return numRating >= _minRating;
      }).toList();
      if (kDebugMode) debugPrint('[MatchScore] After rating filter (min=$_minRating): $before -> ${list.length}');
    }

    // 4. Experience Level
    if (_selectedExperience.isNotEmpty) {
      final before = list.length;
      list = list.where((w) {
        final exp = (w['experience'] ?? w['serviceInfo']?['experience'] ?? '')
            .toString()
            .trim();
        if (exp.isEmpty) return false;
        final expNorm = exp.length > 1
            ? '${exp[0].toUpperCase()}${exp.substring(1).toLowerCase()}'
            : exp;
        return _selectedExperience
            .any((e) => e.toLowerCase() == expNorm.toLowerCase());
      }).toList();
      if (kDebugMode) debugPrint('[MatchScore] After experience filter: $before -> ${list.length}');
    }

    // Compute match score for each worker (0–100)
    for (final w in list) {
      _computeMatchScore(w);
    }

    // Sort: if Nearby is on, distance first then match score; else match score first
    if (_sortByNearby) {
      list.sort((a, b) {
        final aKm = a['distanceKm'];
        final bKm = b['distanceKm'];
        final aVal = aKm is num ? aKm.toDouble() : null;
        final bVal = bKm is num ? bKm.toDouble() : null;
        if (aVal == null && bVal == null) {
          final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
          final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
          return bScore.compareTo(aScore);
        }
        if (aVal == null) return 1;
        if (bVal == null) return -1;
        final byDist = aVal.compareTo(bVal);
        if (byDist != 0) return byDist;
        final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
        final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
        return bScore.compareTo(aScore);
      });
      if (kDebugMode) debugPrint('[MatchScore] Sorted by: distance first, then match score');
    } else {
      list.sort((a, b) {
        final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
        final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
        return bScore.compareTo(aScore);
      });
      if (kDebugMode) debugPrint('[MatchScore] Sorted by: match score (best first)');
    }

    if (kDebugMode) {
      debugPrint('[MatchScore] === Sorted list (top 5) ===');
      for (var i = 0; i < list.length && i < 5; i++) {
        final w = list[i];
        debugPrint('[MatchScore] ${i + 1}. ${w['name']} score=${(w['matchScore'] as num?)?.toStringAsFixed(1) ?? "?"}');
      }
      debugPrint('[MatchScore] === Output: ${list.length} workers ===');
    }

    final state = SearchFilterState(
      sortByNearby: _sortByNearby,
      availableOnly: _availableOnly,
      minRating: _minRating,
      selectedExperience: Set<String>.from(_selectedExperience),
    );
    widget.onApplyFilters(list, state);
    if (!widget.isDropdown) Navigator.pop(context);
  }

  void _resetFilters() {
    setState(() {
      _sortByNearby = false;
      _availableOnly = false;
      _minRating = 0;
      _selectedExperience.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection(
            icon: Icons.location_on_rounded,
            iconColor: const Color(0xFF0ea5e9),
            title: 'Nearby',
            subtitle: 'Sort by distance (nearest first)',
            child: _buildSwitch(
              value: _sortByNearby,
              onChanged: (v) => setState(() => _sortByNearby = v),
            ),
          ),
          const SizedBox(height: 16),
          _buildSection(
            icon: Icons.check_circle_outline_rounded,
            iconColor: const Color(0xFF22c55e),
            title: 'Availability',
            subtitle: 'Show only available workers',
            child: _buildSwitch(
              value: _availableOnly,
              onChanged: (v) => setState(() => _availableOnly = v),
            ),
          ),
          const SizedBox(height: 16),
          _buildSection(
            icon: Icons.star_rounded,
            iconColor: const Color(0xFFf59e0b),
            title: 'Ratings',
            subtitle: 'Minimum star rating',
            child: _buildRatingOptions(),
            childFullWidth: true,
          ),
          const SizedBox(height: 16),
          _buildSection(
            icon: Icons.workspace_premium_rounded,
            iconColor: const Color(0xFF8b5cf6),
            title: 'Experience Level',
            subtitle: 'Select one or more',
            child: _buildExperienceChips(),
            childFullWidth: true,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _applyFilters,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1e40af),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'Apply filters',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.isDropdown) {
      final mediaQuery = MediaQuery.of(context);
      final height = mediaQuery.size.height * 0.85;
      return Padding(
        padding: EdgeInsets.only(bottom: mediaQuery.padding.bottom),
        child: Container(
          height: height,
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text(
                      'Filters',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF0f172a),
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _resetFilters,
                      child: Text(
                        'Reset',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF64748b),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Color(0xFF64748b)),
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.grey[200],
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: content),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.close_rounded,
                color: Color(0xFF1e40af), size: 20),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Filters',
          style: GoogleFonts.poppins(
            color: const Color(0xFF0f172a),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _resetFilters,
            child: Text(
              'Reset',
              style: GoogleFonts.poppins(
                color: const Color(0xFF64748b),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildSection({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Widget child,
    bool childFullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF0f172a),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: const Color(0xFF64748b),
                      ),
                    ),
                  ],
                ),
              ),
              if (!childFullWidth) child,
            ],
          ),
          if (childFullWidth) ...[
            const SizedBox(height: 16),
            child,
          ],
        ],
      ),
    );
  }

  Widget _buildSwitch(
      {required bool value, required ValueChanged<bool> onChanged}) {
    return SizedBox(
      height: 32,
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: const Color(0xFF1e40af),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildRatingOptions() {
    const options = [
      (0, 'Any'),
      (1, '1+'),
      (2, '2+'),
      (3, '3+'),
      (4, '4+'),
      (5, '5'),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.map((opt) {
        final isSelected = _minRating == opt.$1;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _minRating = opt.$1),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFf59e0b).withValues(alpha: 0.15)
                    : const Color(0xFFf1f5f9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      isSelected ? const Color(0xFFf59e0b) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (opt.$1 > 0) ...[
                    Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: isSelected
                          ? const Color(0xFFf59e0b)
                          : const Color(0xFF94a3b8),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    opt.$2,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF0f172a)
                          : const Color(0xFF64748b),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildExperienceChips() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: _experienceLevels.map((level) {
        final isSelected = _selectedExperience.contains(level);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                if (isSelected) {
                  _selectedExperience.remove(level);
                } else {
                  _selectedExperience.add(level);
                }
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF8b5cf6).withValues(alpha: 0.15)
                    : const Color(0xFFf1f5f9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      isSelected ? const Color(0xFF8b5cf6) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    level,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF0f172a)
                          : const Color(0xFF64748b),
                    ),
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_rounded,
                        size: 18, color: const Color(0xFF8b5cf6)),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
