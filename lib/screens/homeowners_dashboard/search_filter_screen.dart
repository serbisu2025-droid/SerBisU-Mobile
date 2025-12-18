import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get_x/get.dart';

class SearchFilterScreen extends StatefulWidget {
  final List<Map<String, dynamic>> providers;
  final Function(List<Map<String, dynamic>>) onApplyFilters;

  const SearchFilterScreen({
    super.key,
    required this.providers,
    required this.onApplyFilters,
  });

  @override
  State<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

class _SearchFilterScreenState extends State<SearchFilterScreen> {
  // Filter states
  double _ratingValue = 0.0;
  RangeValues _priceRange = const RangeValues(0, 1000);
  String _selectedAvailability = 'Any';
  final Set<String> _selectedServiceTypes = {};
  final Set<String> _selectedExperience = {};
  final Set<String> _selectedSpecializations = {};

  // Lists for filter options
  List<String> _serviceTypes = [];
  List<String> _specializations = [];
  double _maxPrice = 1000;

  @override
  void initState() {
    super.initState();
    _initializeFilterOptions();
  }

  void _initializeFilterOptions() {
    // Extract unique service types and specializations from providers
    final serviceTypes = <String>{};
    final specializations = <String>{};
    double maxPrice = 0;

    for (final provider in widget.providers) {
      // Add service type
      if (provider['serviceType'] != null) {
        serviceTypes.add(provider['serviceType']);
      }

      // Add specializations from skills
      final skills = List<String>.from(provider['skills'] ?? []);
      specializations.addAll(skills);

      // Update max price
      final price = double.tryParse(provider['price']?.toString() ?? '0') ?? 0;
      if (price > maxPrice) maxPrice = price;
    }

    setState(() {
      _serviceTypes = serviceTypes.toList()..sort();
      _specializations = specializations.toList()..sort();
      _maxPrice = maxPrice;
      _priceRange = RangeValues(0, maxPrice);
    });
  }

  void _applyFilters() {
    List<Map<String, dynamic>> filteredProviders = List.from(widget.providers);

    // Apply service type filter
    if (_selectedServiceTypes.isNotEmpty) {
      filteredProviders = filteredProviders.where((provider) {
        return _selectedServiceTypes.contains(provider['serviceType']);
      }).toList();
    }

    // Apply availability filter
    if (_selectedAvailability != 'Any') {
      filteredProviders = filteredProviders.where((provider) {
        final availability = provider['availability'] ?? 'Available';
        return availability == _selectedAvailability;
      }).toList();
    }

    // Apply rating filter
    if (_ratingValue > 0) {
      filteredProviders = filteredProviders.where((provider) {
        final rating = (provider['rating'] ?? 0.0).toDouble();
        return rating >= _ratingValue;
      }).toList();
    }

    // Apply price range filter
    filteredProviders = filteredProviders.where((provider) {
      final price = double.tryParse(provider['price']?.toString() ?? '0') ?? 0;
      return price >= _priceRange.start && price <= _priceRange.end;
    }).toList();

    // Apply experience filter
    if (_selectedExperience.isNotEmpty) {
      filteredProviders = filteredProviders.where((provider) {
        final experience = provider['experience'] ?? '0-1 years';
        return _selectedExperience.contains(experience);
      }).toList();
    }

    // Apply specializations filter
    if (_selectedSpecializations.isNotEmpty) {
      filteredProviders = filteredProviders.where((provider) {
        final skills = List<String>.from(provider['skills'] ?? []);
        return skills.any((skill) => _selectedSpecializations.contains(skill));
      }).toList();
    }

    widget.onApplyFilters(filteredProviders);
    Get.back();
  }

  void _resetFilters() {
    setState(() {
      _selectedServiceTypes.clear();
      _selectedAvailability = 'Any';
      _ratingValue = 0.0;
      _priceRange = RangeValues(0, _maxPrice);
      _selectedExperience.clear();
      _selectedSpecializations.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Filter Results',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _resetFilters,
            child: Text(
              'Reset',
              style: GoogleFonts.poppins(
                color: const Color(0xFF003B73),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle('Service Type'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _serviceTypes.map((type) {
                  return _buildFilterChip(type, _selectedServiceTypes);
                }).toList(),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Availability'),
              const SizedBox(height: 12),
              _buildRadioOption('Any', _selectedAvailability),
              _buildRadioOption('Available Now', _selectedAvailability),
              _buildRadioOption('Available Today', _selectedAvailability),
              _buildRadioOption('Available This Week', _selectedAvailability),
              const SizedBox(height: 24),
              _buildSectionTitle('Rating'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    _ratingValue.toStringAsFixed(1),
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.star, color: Colors.amber, size: 20),
                ],
              ),
              Slider(
                value: _ratingValue,
                min: 0,
                max: 5,
                divisions: 10,
                activeColor: const Color(0xFF003B73),
                onChanged: (value) {
                  setState(() {
                    _ratingValue = value;
                  });
                },
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Pricing'),
              const SizedBox(height: 12),
              RangeSlider(
                values: _priceRange,
                min: 0,
                max: _maxPrice,
                divisions: 20,
                activeColor: const Color(0xFF003B73),
                labels: RangeLabels(
                  '\$${_priceRange.start.round()}',
                  '\$${_priceRange.end.round()}',
                ),
                onChanged: (values) {
                  setState(() {
                    _priceRange = values;
                  });
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '\$${_priceRange.start.round()}',
                      style: GoogleFonts.poppins(
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      '\$${_priceRange.end.round()}',
                      style: GoogleFonts.poppins(
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Experience Level'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  '0-1 years',
                  '1-3 years',
                  '3-5 years',
                  '5+ years',
                ].map((level) {
                  return _buildFilterChip(level, _selectedExperience);
                }).toList(),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Specializations'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _specializations.map((spec) {
                  return _buildFilterChip(spec, _selectedSpecializations);
                }).toList(),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _applyFilters,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF003B73),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Apply Filter',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildFilterChip(String label, Set<String> selectedSet) {
    final isSelected = selectedSet.contains(label);
    return FilterChip(
      selected: isSelected,
      label: Text(
        label,
        style: GoogleFonts.poppins(
          color: isSelected ? const Color(0xFF003B73) : Colors.black87,
        ),
      ),
      onSelected: (selected) {
        setState(() {
          if (selected) {
            selectedSet.add(label);
          } else {
            selectedSet.remove(label);
          }
        });
      },
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFF003B73).withValues(alpha: 0.1),
      checkmarkColor: const Color(0xFF003B73),
    );
  }

  Widget _buildRadioOption(String value, String groupValue) {
    return RadioListTile<String>(
      title: Text(
        value,
        style: GoogleFonts.poppins(
          color: Colors.black87,
        ),
      ),
      value: value,
      groupValue: groupValue,
      onChanged: (newValue) {
        setState(() {
          _selectedAvailability = newValue!;
        });
      },
      activeColor: const Color(0xFF003B73),
    );
  }
}
