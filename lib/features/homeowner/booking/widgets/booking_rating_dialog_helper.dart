import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';

class BookingRatingDialogHelper {
  static void showRatingDialog(BuildContext context, String bookingId,
      {VoidCallback? onSuccess}) async {
    // Get booking data first to display details
    try {
      debugPrint('Fetching booking data for ID: $bookingId');
      final bookingDoc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .get();

      if (!bookingDoc.exists) {
        debugPrint('Booking not found: $bookingId');
        Fluttertoast.showToast(
          msg: 'Booking information not found',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        return;
      }

      if (!context.mounted) return;

      final bookingData = bookingDoc.data() as Map<String, dynamic>;
      final workerId = bookingData['workerId'] ?? 'unknown-worker';
      final jobType = bookingData['jobType'] ?? 'Service';

      // Try to get worker name, but use default if not available
      String workerName = 'Skilled Worker';
      try {
        if (workerId != 'test-worker-id' && workerId != 'unknown-worker') {
          final workerDoc = await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(workerId)
              .get();

          if (workerDoc.exists) {
            final workerData = workerDoc.data();
            final personalInfo =
                workerData?['personalInfo'] as Map<String, dynamic>?;
            if (personalInfo != null && personalInfo.containsKey('fullName')) {
              workerName = personalInfo['fullName'];
            }
          }
        }
      } catch (e) {
        debugPrint('Error getting worker details: $e');
      }

      debugPrint('Showing rating dialog for $jobType by $workerName');

      double rating = 5.0; // Default rating
      String comment = ''; // Optional comment
      bool isSubmitting = false; // Loading state

      if (!context.mounted) return;

      showDialog(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => StatefulBuilder(
          builder: (stfContext, setState) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(stfContext).size.width * 0.9,
                maxHeight: MediaQuery.of(stfContext).size.height * 0.8,
              ),
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Close button
                      Align(
                        alignment: Alignment.topRight,
                        child: IconButton(
                          onPressed: () => Navigator.of(stfContext).pop(),
                          icon: Icon(Icons.close, color: Colors.grey[600]),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Service info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                const Color(0xFF003B73).withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Service Details',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Service: $jobType',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              'Worker: $workerName',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Stars row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 1; i <= 5; i++)
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  rating = i.toDouble();
                                });
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: Icon(
                                  i <= rating ? Icons.star : Icons.star_border,
                                  color: const Color(0xFF003B73),
                                  size: 35,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Rating message
                      Text(
                        'How would you rate your overall experience with this service?',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Comment field
                      TextField(
                        onChanged: (value) {
                          comment = value;
                        },
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText:
                              'Share your experience, suggestions, or feedback...',
                          hintStyle: GoogleFonts.poppins(
                            color: Colors.grey[400],
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Colors.grey[400]!),
                          ),
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  try {
                                    // Show loading state
                                    setState(() {
                                      isSubmitting = true;
                                    });

                                    // Submit the rating
                                    await _submitRating(
                                        bookingId, workerId, rating, comment);

                                    // Close dialog only after successful submission
                                    if (stfContext.mounted) {
                                      Navigator.of(stfContext).pop();
                                      Fluttertoast.showToast(
                                        msg: 'Rating submitted successfully!',
                                        toastLength: Toast.LENGTH_SHORT,
                                        gravity: ToastGravity.BOTTOM,
                                        backgroundColor: Colors.green,
                                        textColor: Colors.white,
                                      );
                                      if (onSuccess != null) {
                                        onSuccess();
                                      }
                                    }
                                  } catch (e) {
                                    debugPrint(
                                        'Error in rating submission: $e');
                                    // Reset loading state
                                    if (stfContext.mounted) {
                                      setState(() {
                                        isSubmitting = false;
                                      });
                                    }
                                    Fluttertoast.showToast(
                                      msg:
                                          'Failed to submit rating. Please try again.',
                                      toastLength: Toast.LENGTH_SHORT,
                                      gravity: ToastGravity.BOTTOM,
                                      backgroundColor: Colors.red,
                                      textColor: Colors.white,
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: isSubmitting
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Submitting...',
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  'Submit Rating',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error showing rating dialog: $e');
      Fluttertoast.showToast(
        msg: 'Error showing rating dialog: $e',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  static Future<void> _submitRating(
      String bookingId, String workerId, double rating, String comment) async {
    try {
      debugPrint(
          'Submitting rating: $rating for booking $bookingId, worker $workerId');

      // Update the booking with the rating
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({
        'rating': rating,
        'ratingComment': comment,
        'ratedAt': FieldValue.serverTimestamp(),
      });

      // Skip worker rating update for test workers
      if (workerId != 'test-worker-id' && workerId != 'unknown-worker') {
        // Also update the Skilled Worker's ratings
        final workerDoc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(workerId)
            .get();

        if (workerDoc.exists) {
          final workerData = workerDoc.data() as Map<String, dynamic>;

          // Get current rating value (safely handle different types)
          double currentRating = 0.0;
          if (workerData.containsKey('rating')) {
            final ratingValue = workerData['rating'];
            if (ratingValue is num) {
              currentRating = ratingValue.toDouble();
            } else if (ratingValue is String) {
              currentRating = double.tryParse(ratingValue) ?? 0.0;
            }
          }

          // Get total ratings value (safely handle different types)
          int totalRatings = 0;
          if (workerData.containsKey('totalRatings')) {
            final totalRatingsValue = workerData['totalRatings'];
            if (totalRatingsValue is num) {
              totalRatings = totalRatingsValue.toInt();
            } else if (totalRatingsValue is String) {
              totalRatings = int.tryParse(totalRatingsValue) ?? 0;
            }
          }

          // Calculate new average rating
          final newTotalRatings = totalRatings + 1;
          final newRating =
              ((currentRating * totalRatings) + rating) / newTotalRatings;

          // Update worker document
          await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(workerId)
              .update({
            'rating': double.parse(newRating.toStringAsFixed(1)),
            'totalRatings': newTotalRatings,
          });
        }
      }
    } catch (e) {
      debugPrint('Error in _submitRating: $e');
      rethrow;
    }
  }
}
