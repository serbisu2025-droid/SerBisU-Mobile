import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PerformanceStatsScreen extends StatefulWidget {
  const PerformanceStatsScreen({super.key});

  @override
  State<PerformanceStatsScreen> createState() => _PerformanceStatsScreenState();
}

class _PerformanceStatsScreenState extends State<PerformanceStatsScreen> {
  bool _isLoading = true;
  String _selectedPeriod = 'Weekly';
  final List<String> _periods = ['Weekly', 'Monthly', 'Yearly'];

  // Stats data
  double _averageRating = 0.0;
  int _totalJobs = 0;
  int _jobsThisWeek = 0;
  double _completionRate = 0.0;
  int _totalCustomers = 0;
  List<Map<String, dynamic>> _weeklyJobData = [];
  List<Map<String, dynamic>> _ratingDistribution = [];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Firestore references
      final bookingsRef = FirebaseFirestore.instance.collection('bookings');
      final ratingsRef = FirebaseFirestore.instance.collection('ratings');

      // Get all jobs for this worker
      final allJobsSnapshot =
          await bookingsRef.where('workerId', isEqualTo: currentUser.uid).get();

      // Get completed and confirmed jobs
      final jobsSnapshot = await bookingsRef
          .where('workerId', isEqualTo: currentUser.uid)
          .where('status', whereIn: ['Completed', 'Confirmed']).get();

      _totalJobs = jobsSnapshot.docs.length;

      // Calculate completion rate
      final allJobs = allJobsSnapshot.docs.length;
      if (allJobs > 0) {
        _completionRate = (_totalJobs / allJobs) * 100;
      }

      // Get unique customers
      final uniqueCustomers = <String>{};
      for (final doc in jobsSnapshot.docs) {
        final data = doc.data();
        final customerId = data['homeownerId'];
        if (customerId != null) {
          uniqueCustomers.add(customerId);
        }
      }
      _totalCustomers = uniqueCustomers.length;

      // Get jobs per week (last 4 weeks)
      final now = DateTime.now();
      final fourWeeksAgo = now.subtract(const Duration(days: 28));

      // Group by week
      final weeklyJobs = <String, int>{};
      for (int i = 0; i < 4; i++) {
        final weekStart = now.subtract(Duration(days: 7 * i + now.weekday - 1));
        final weekLabel = DateFormat('MMM d').format(weekStart);
        weeklyJobs[weekLabel] = 0;
      }

      _jobsThisWeek = 0; // Reset before counting

      // Process booking dates
      for (final doc in allJobsSnapshot.docs) {
        final data = doc.data();
        DateTime? bookingDate;

        // Try to extract date from different possible fields
        if (data.containsKey('bookingDetails') &&
            data['bookingDetails'] is Map &&
            data['bookingDetails'].containsKey('date')) {
          final dateField = data['bookingDetails']['date'];
          if (dateField is Timestamp) {
            bookingDate = dateField.toDate();
          }
        } else if (data.containsKey('date')) {
          final dateField = data['date'];
          if (dateField is Timestamp) {
            bookingDate = dateField.toDate();
          } else if (dateField is String) {
            try {
              bookingDate = DateTime.parse(dateField);
            } catch (_) {}
          }
        } else if (data.containsKey('createdAt')) {
          final createdAt = data['createdAt'];
          if (createdAt is Timestamp) {
            bookingDate = createdAt.toDate();
          }
        }

        if (bookingDate == null) continue;

        // Skip dates older than 4 weeks
        if (bookingDate.isBefore(fourWeeksAgo)) continue;

        // Check if it's this week
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        if (bookingDate.isAfter(startOfWeek)) {
          _jobsThisWeek++;
        }

        // Find which week this belongs to
        for (int i = 0; i < 4; i++) {
          final weekStart =
              now.subtract(Duration(days: 7 * i + now.weekday - 1));
          final weekEnd = weekStart.add(const Duration(days: 6));

          if (bookingDate.isAfter(weekStart) &&
              bookingDate.isBefore(weekEnd.add(const Duration(days: 1)))) {
            final weekLabel = DateFormat('MMM d').format(weekStart);
            weeklyJobs[weekLabel] = (weeklyJobs[weekLabel] ?? 0) + 1;
            break;
          }
        }
      }

      // Convert map to list for charts
      _weeklyJobData = weeklyJobs.entries
          .map((entry) => {
                'week': entry.key,
                'jobs': entry.value,
              })
          .toList();

      // Sort weekly data by date (oldest first)
      _weeklyJobData = _weeklyJobData.reversed.toList();

      // Get ratings for this worker
      final ratingsSnapshot =
          await ratingsRef.where('workerId', isEqualTo: currentUser.uid).get();

      // If ratings collection is empty, try to get ratings from bookings
      if (ratingsSnapshot.docs.isEmpty) {
        final completedJobsWithRatings = jobsSnapshot.docs.where((doc) {
          final data = doc.data();
          return data.containsKey('rating') && data['rating'] is num;
        }).toList();

        if (completedJobsWithRatings.isNotEmpty) {
          double totalRating = 0;
          final ratings = <double>[];

          for (final doc in completedJobsWithRatings) {
            final data = doc.data();
            final rating = (data['rating'] as num).toDouble();
            totalRating += rating;
            ratings.add(rating);
          }

          _averageRating = totalRating / completedJobsWithRatings.length;

          // Rating distribution
          final distribution = <int, int>{};
          for (int i = 1; i <= 5; i++) {
            distribution[i] = 0;
          }

          for (final rating in ratings) {
            final ratingInt = rating.round();
            distribution[ratingInt] = (distribution[ratingInt] ?? 0) + 1;
          }

          _ratingDistribution = distribution.entries
              .map((entry) => {
                    'rating': entry.key,
                    'count': entry.value,
                  })
              .toList();
        }
      } else {
        // Process ratings from ratings collection
        double totalRating = 0;
        final ratings = <double>[];

        for (final doc in ratingsSnapshot.docs) {
          final data = doc.data();
          if (data.containsKey('rating') && data['rating'] is num) {
            final rating = (data['rating'] as num).toDouble();
            totalRating += rating;
            ratings.add(rating);
          }
        }

        if (ratingsSnapshot.docs.isNotEmpty) {
          _averageRating = totalRating / ratingsSnapshot.docs.length;
        }

        // Rating distribution
        final distribution = <int, int>{};
        for (int i = 1; i <= 5; i++) {
          distribution[i] = 0;
        }

        for (final rating in ratings) {
          final ratingInt = rating.round();
          distribution[ratingInt] = (distribution[ratingInt] ?? 0) + 1;
        }

        _ratingDistribution = distribution.entries
            .map((entry) => {
                  'rating': entry.key,
                  'count': entry.value,
                })
            .toList();
      }

      // Sort rating distribution by rating value (1-5)
      _ratingDistribution
          .sort((a, b) => (a['rating'] as int).compareTo(b['rating'] as int));

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to load statistics: ${e.toString()}',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af), // #1e40af
                Color(0xFF3b82f6), // #3b82f6
              ],
            ),
          ),
        ),
        title: Text(
          'Performance Stats',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            onPressed: _loadStats,
          ),
        ],
      ),
      body: _isLoading
          ? SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Skeleton for Summary Cards
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Skeleton for title
                        Container(
                          width: 180,
                          height: 20,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Skeleton grid
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          childAspectRatio: 3.0,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          children: List.generate(
                            4,
                            (index) => _buildSkeletonCard(),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Skeleton for Jobs Chart
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Skeleton for title
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                width: 120,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              Container(
                                width: 80,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Skeleton for chart
                          Container(
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Container(
                                width: 100,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Skeleton for Rating Chart
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Skeleton for title
                          Container(
                            width: 150,
                            height: 18,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Skeleton for chart
                          Container(
                            height: 160,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Container(
                                width: 100,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Skeleton for Growth Tips
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F0F7).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Skeleton for title
                          Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 180,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Skeleton tips
                          for (int i = 0; i < 4; i++) ...[
                            _buildSkeletonTip(),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary Cards
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Key Performance Indicators',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            childAspectRatio: 3.0,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            children: [
                              _buildStatCard(
                                'Average Rating',
                                _averageRating.toStringAsFixed(1),
                                Icons.star,
                                Colors.amber,
                                subtitle:
                                    'Based on ${_ratingDistribution.fold(0, (previousSum, item) => previousSum + (item['count'] as int))} reviews',
                              ),
                              _buildStatCard(
                                'Total Jobs',
                                _totalJobs.toString(),
                                Icons.work,
                                Colors.blue,
                                subtitle: '$_jobsThisWeek this week',
                              ),
                              _buildStatCard(
                                'Completion Rate',
                                '${_completionRate.toStringAsFixed(0)}%',
                                Icons.check_circle,
                                Colors.green,
                                subtitle: 'Jobs completed successfully',
                              ),
                              _buildStatCard(
                                'Unique Customers',
                                _totalCustomers.toString(),
                                Icons.people,
                                Colors.purple,
                                subtitle: 'Total served',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Jobs per Week Chart
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Jobs Over Time',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                DropdownButton<String>(
                                  value: _selectedPeriod,
                                  underline: Container(),
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                  items: _periods.map((String period) {
                                    return DropdownMenuItem<String>(
                                      value: period,
                                      child: Text(
                                        period,
                                        style:
                                            GoogleFonts.poppins(fontSize: 14),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (String? newValue) {
                                    if (newValue != null) {
                                      setState(() {
                                        _selectedPeriod = newValue;
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 200,
                              child: _weeklyJobData.isEmpty
                                  ? Center(
                                      child: Text(
                                        'No job data available',
                                        style: GoogleFonts.poppins(
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    )
                                  : BarChart(
                                      BarChartData(
                                        alignment:
                                            BarChartAlignment.spaceAround,
                                        maxY: _weeklyJobData.isEmpty
                                            ? 5
                                            : (_weeklyJobData
                                                        .map((data) =>
                                                            data['jobs'] as int)
                                                        .reduce((a, b) =>
                                                            a > b ? a : b) +
                                                    2)
                                                .toDouble(),
                                        barTouchData: BarTouchData(
                                          enabled: true,
                                        ),
                                        titlesData: FlTitlesData(
                                          show: true,
                                          bottomTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              getTitlesWidget: (value, meta) {
                                                if (value >= 0 &&
                                                    value <
                                                        _weeklyJobData.length) {
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 8.0),
                                                    child: Text(
                                                      _weeklyJobData[value
                                                              .toInt()]['week']
                                                          .toString(),
                                                      style:
                                                          GoogleFonts.poppins(
                                                        fontSize: 12,
                                                        color: Colors.grey[600],
                                                      ),
                                                    ),
                                                  );
                                                }
                                                return const SizedBox();
                                              },
                                            ),
                                          ),
                                          leftTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              getTitlesWidget: (value, meta) {
                                                if (value == 0) {
                                                  return const SizedBox();
                                                }
                                                if (value % 1 == 0) {
                                                  return Text(
                                                    value.toInt().toString(),
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 12,
                                                      color: Colors.grey[600],
                                                    ),
                                                  );
                                                }
                                                return const SizedBox();
                                              },
                                            ),
                                          ),
                                          topTitles: AxisTitles(
                                            sideTitles:
                                                SideTitles(showTitles: false),
                                          ),
                                          rightTitles: AxisTitles(
                                            sideTitles:
                                                SideTitles(showTitles: false),
                                          ),
                                        ),
                                        borderData: FlBorderData(show: false),
                                        gridData: FlGridData(
                                          show: true,
                                          horizontalInterval: 1,
                                          getDrawingHorizontalLine: (value) =>
                                              FlLine(
                                            color: Colors.grey[200],
                                            strokeWidth: 1,
                                          ),
                                        ),
                                        barGroups: List.generate(
                                          _weeklyJobData.length,
                                          (index) => BarChartGroupData(
                                            x: index,
                                            barRods: [
                                              BarChartRodData(
                                                toY: (_weeklyJobData[index]
                                                        ['jobs'] as int)
                                                    .toDouble(),
                                                color: const Color(0xFF003B73),
                                                width: 20,
                                                borderRadius:
                                                    const BorderRadius.only(
                                                  topLeft: Radius.circular(4),
                                                  topRight: Radius.circular(4),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Rating Distribution Chart
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rating Distribution',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 160,
                              child: _ratingDistribution.isEmpty
                                  ? Center(
                                      child: Text(
                                        'No rating data available',
                                        style: GoogleFonts.poppins(
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    )
                                  : BarChart(
                                      BarChartData(
                                        alignment:
                                            BarChartAlignment.spaceAround,
                                        maxY: _ratingDistribution.isEmpty
                                            ? 5
                                            : (_ratingDistribution
                                                        .map((data) =>
                                                            data['count']
                                                                as int)
                                                        .reduce((a, b) =>
                                                            a > b ? a : b) +
                                                    2)
                                                .toDouble(),
                                        barTouchData: BarTouchData(
                                          enabled: true,
                                        ),
                                        titlesData: FlTitlesData(
                                          show: true,
                                          bottomTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              getTitlesWidget: (value, meta) {
                                                if (value >= 0 &&
                                                    value <
                                                        _ratingDistribution
                                                            .length) {
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 8.0),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          _ratingDistribution[value
                                                                      .toInt()]
                                                                  ['rating']
                                                              .toString(),
                                                          style: GoogleFonts
                                                              .poppins(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .grey[600],
                                                          ),
                                                        ),
                                                        const Icon(Icons.star,
                                                            color: Colors.amber,
                                                            size: 16),
                                                      ],
                                                    ),
                                                  );
                                                }
                                                return const SizedBox();
                                              },
                                            ),
                                          ),
                                          leftTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              getTitlesWidget: (value, meta) {
                                                if (value == 0) {
                                                  return const SizedBox();
                                                }
                                                if (value % 1 == 0) {
                                                  return Text(
                                                    value.toInt().toString(),
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 12,
                                                      color: Colors.grey[600],
                                                    ),
                                                  );
                                                }
                                                return const SizedBox();
                                              },
                                            ),
                                          ),
                                          topTitles: AxisTitles(
                                            sideTitles:
                                                SideTitles(showTitles: false),
                                          ),
                                          rightTitles: AxisTitles(
                                            sideTitles:
                                                SideTitles(showTitles: false),
                                          ),
                                        ),
                                        borderData: FlBorderData(show: false),
                                        gridData: FlGridData(
                                          show: true,
                                          horizontalInterval: 1,
                                          getDrawingHorizontalLine: (value) =>
                                              FlLine(
                                            color: Colors.grey[200],
                                            strokeWidth: 1,
                                          ),
                                        ),
                                        barGroups: List.generate(
                                          _ratingDistribution.length,
                                          (index) => BarChartGroupData(
                                            x: index,
                                            barRods: [
                                              BarChartRodData(
                                                toY: (_ratingDistribution[index]
                                                        ['count'] as int)
                                                    .toDouble(),
                                                color: Colors.amber,
                                                width: 20,
                                                borderRadius:
                                                    const BorderRadius.only(
                                                  topLeft: Radius.circular(4),
                                                  topRight: Radius.circular(4),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Growth Tips
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F0F7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.trending_up,
                                    color: Color(0xFF003B73)),
                                const SizedBox(width: 8),
                                Text(
                                  'Tips to Grow Your Business',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF003B73),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildTipItem(
                              'Respond Quickly',
                              'Clients value fast response times. Try to respond to inquiries within an hour.',
                              Icons.timer,
                            ),
                            const SizedBox(height: 12),
                            _buildTipItem(
                              'Ask for Reviews',
                              'Politely ask satisfied customers to leave a review after job completion.',
                              Icons.star,
                            ),
                            const SizedBox(height: 12),
                            _buildTipItem(
                              'Consistency is Key',
                              'Maintain a consistent schedule and service quality to build trust.',
                              Icons.repeat,
                            ),
                            const SizedBox(height: 12),
                            _buildTipItem(
                              'Optimize Your Pricing',
                              'Review your pricing regularly to stay competitive in the market.',
                              Icons.attach_money,
                            ),
                            const SizedBox(height: 12),
                            _buildTipItem(
                              'Expand Your Skills',
                              'Consider adding complementary services to attract more customers.',
                              Icons.school,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color,
      {String? subtitle}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 12),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[600],
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 7,
                      color: Colors.grey[500],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipItem(String title, String description, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF003B73).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF003B73), size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Text(
                description,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSkeletonCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 40,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonTip() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 120,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: MediaQuery.of(context).size.width * 0.6,
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
