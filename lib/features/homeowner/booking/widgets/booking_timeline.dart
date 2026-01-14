import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BookingTimeline extends StatelessWidget {
  final int currentStep;

  const BookingTimeline({
    super.key,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final steps = [
      'Time',
      'Address',
      'Summary',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      color: Colors.white,
      child: Column(
        children: [
          // Step circles and connectors
          Row(
            children: [
              // Step 1
              _buildStepCircle(1, currentStep >= 1),
              
              // Connector between 1 and 2
              Expanded(
                child: Container(
                  height: 1.5,
                  color: currentStep >= 2 ? const Color(0xFF003B73) : Colors.grey[300],
                ),
              ),
              
              // Step 2
              _buildStepCircle(2, currentStep >= 2),
              
              // Connector between 2 and 3
              Expanded(
                child: Container(
                  height: 1.5,
                  color: currentStep >= 3 ? const Color(0xFF003B73) : Colors.grey[300],
                ),
              ),
              
              // Step 3
              _buildStepCircle(3, currentStep >= 3),
            ],
          ),
          
          const SizedBox(height: 8),
          
          // Step labels
          Row(
            children: [
              Expanded(
                child: Text(
                  steps[0],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: currentStep >= 1 ? FontWeight.w600 : FontWeight.normal,
                    color: currentStep >= 1 ? const Color(0xFF003B73) : Colors.grey[500],
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  steps[1],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: currentStep >= 2 ? FontWeight.w600 : FontWeight.normal,
                    color: currentStep >= 2 ? const Color(0xFF003B73) : Colors.grey[500],
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  steps[2],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: currentStep >= 3 ? FontWeight.w600 : FontWeight.normal,
                    color: currentStep >= 3 ? const Color(0xFF003B73) : Colors.grey[500],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepCircle(int step, bool isActive) {
    
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF003B73) : Colors.grey[200],
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          step.toString(),
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: isActive ? Colors.white : Colors.grey[600],
          ),
        ),
      ),
    );
  }
} 