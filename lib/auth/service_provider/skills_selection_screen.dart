import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'price_rate_screen.dart';
import 'utils/registration_progress.dart';

class SkillsSelectionScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const SkillsSelectionScreen({
    super.key,
    required this.userData,
  });

  @override
  State<SkillsSelectionScreen> createState() => _SkillsSelectionScreenState();
}

class _SkillsSelectionScreenState extends State<SkillsSelectionScreen> {
  final Set<String> _selectedSkills = {};
  
  // Add skills based on service type
  Map<String, List<String>> serviceTypeSkills = {
    'Air Condition': [
      'AC Installation',
      'AC Repair',
      'AC Maintenance',
      'Duct Cleaning',
      'Filter Replacement',
      'Refrigerant Charging',
      'Thermostat Installation',
      'Emergency Repair',
    ],
    'Electric': [
      'Wiring',
      'Circuit Installation',
      'Light Fixtures',
      'Outlet Repair',
      'Panel Upgrade',
      'Ceiling Fan',
      'Safety Inspection',
      'Surge Protection',
    ],
    'Plumber': [
      'Sink Installation',
      'Toilet Repair',
      'Pipe Fitting',
      'Drain Cleaning',
      'Water Heater',
      'Shower Installation',
      'Faucet Repair',
      'Leak Detection',
    ],
    'Home Flooring': [
      'Tile Installation',
      'Hardwood Flooring',
      'Carpet Installation',
      'Floor Repair',
      'Laminate Flooring',
      'Floor Polishing',
      'Grout Cleaning',
      'Vinyl Installation',
    ],
    'Carpentry': [
      'Cabinet Making',
      'Door Installation',
      'Furniture Repair',
      'Flooring',
      'Trim Work',
      'Deck Building',
      'Window Installation',
      'Custom Shelving',
    ],
    'Interior': [
      'Wall Painting',
      'Ceiling Painting',
      'Wallpaper Installation',
      'Trim Painting',
      'Color Consultation',
      'Texture Application',
      'Paint Removal',
      'Surface Preparation',
    ],
    'Exterior': [
      'House Painting',
      'Deck Staining',
      'Fence Painting',
      'Pressure Washing',
      'Siding Painting',
      'Weatherproofing',
      'Paint Stripping',
      'Garage Painting',
    ],
    'Door': [
      'Door Installation',
      'Door Repair',
      'Lock Installation',
      'Sliding Door Repair',
      'Door Frame Repair',
      'Door Painting',
      'Security Door Installation',
      'Door Hardware Replacement',
    ],
    'Shelving': [
      'Custom Shelving Design',
      'Shelf Installation',
      'Bookshelf Assembly',
      'Floating Shelf Installation',
      'Storage Solution Design',
      'Shelving Repair',
      'Wall Mounting',
      'Display Shelf Installation',
    ],
    'Sliding repair': [
      'Sliding Door Repair',
      'Sliding Window Repair',
      'Sliding Mechanism Replacement',
      'Track Cleaning',
      'Roller Replacement',
      'Glass Repair',
      'Weatherstripping',
      'Lock Repair',
    ],
    'Gutter': [
      'Gutter Installation',
      'Gutter Cleaning',
      'Gutter Repair',
      'Downspout Installation',
      'Leaf Guard Installation',
      'Gutter Maintenance',
      'Roof Edge Repair',
      'Water Diversion Solutions',
    ],
    'Laundry': [
      'Washing Machine Installation',
      'Dryer Installation',
      'Washer Repair',
      'Dryer Repair',
      'Laundry Room Setup',
      'Vent Cleaning',
      'Water Connection Setup',
      'Laundry Organization',
    ],
    'Drilling': [
      'Wall Drilling',
      'Concrete Drilling',
      'Precise Hole Making',
      'Mounting Installation',
      'Hardware Installation',
      'Tile Drilling',
      'Masonry Drilling',
      'Wood Drilling',
    ],
    'Lawn': [
      'Lawn Mowing',
      'Lawn Edging',
      'Grass Planting',
      'Fertilization',
      'Weed Control',
      'Irrigation Setup',
      'Lawn Aeration',
      'Seasonal Maintenance',
    ],
    'Weed control': [
      'Manual Weed Removal',
      'Herbicide Application',
      'Preventive Treatment',
      'Garden Bed Maintenance',
      'Lawn Weed Control',
      'Organic Weed Solutions',
      'Mulching Services',
      'Landscape Fabric Installation',
    ],
    'Furniture': [
      'Furniture Assembly',
      'Furniture Repair',
      'Upholstery Work',
      'Custom Furniture Making',
      'Furniture Restoration',
      'Furniture Painting',
      'Furniture Moving',
      'Design Consultation',
    ],
    'Wall': [
      'Wall Painting',
      'Wallpaper Installation',
      'Wall Repair',
      'Texture Application',
      'Wall Decoration',
      'Paneling Installation',
      'Wall Insulation',
      'Accent Wall Creation',
    ],
    'Dish wash': [
      'Dishwasher Installation',
      'Dishwasher Repair',
      'Plumbing Connection',
      'Drainage Solutions',
      'Dishwasher Maintenance',
      'Leak Repair',
      'Water Line Installation',
      'Electrical Connection',
    ],
    'Loading': [
      'Furniture Moving',
      'Heavy Item Loading',
      'Truck Loading',
      'Safe Item Transport',
      'Piano Moving',
      'Appliance Loading',
      'Moving Supply Provision',
      'Organization During Loading',
    ],
    'Cutting': [
      'Wood Cutting',
      'Metal Cutting',
      'Precision Cutting',
      'Material Sizing',
      'Custom Cuts',
      'Edge Finishing',
      'Pattern Cutting',
      'Project-based Cutting',
    ],
    'Manicure': [
      'Basic Manicure',
      'Gel Manicure',
      'Acrylic Nails',
      'Nail Art',
      'French Manicure',
      'Nail Repair',
      'Cuticle Care',
      'Hand Massage',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final serviceType = widget.userData['serviceInfo']?['serviceType'] ?? '';
    final availableSkills = serviceTypeSkills[serviceType] ?? [];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Service Provider Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: RegistrationProgress.buildProgressIndicator(
                ServiceProviderRegistrationScreen.skills
              ),
            ),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Your Skills',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1E1E1E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose the skills that best describe your expertise',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: availableSkills.map((skill) {
                          final isSelected = _selectedSkills.contains(skill);
                          return FilterChip(
                            selected: isSelected,
                            label: Text(skill),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedSkills.add(skill);
                                } else {
                                  _selectedSkills.remove(skill);
                                }
                              });
                            },
                            backgroundColor: Colors.grey[100],
                            selectedColor: const Color(0xFF003B73),
                            checkmarkColor: Colors.white,
                            labelStyle: GoogleFonts.poppins(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontSize: 14,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: ElevatedButton(
                onPressed: _selectedSkills.isEmpty
                    ? null
                    : () {
                        final updatedUserData = {
                          ...widget.userData,
                          'skills': _selectedSkills.toList(),
                        };

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PriceRateScreen(
                              userData: updatedUserData,
                            ),
                          ),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                  minimumSize: const Size(double.infinity, 56),
                ),
                child: Text(
                  'Continue',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
} 