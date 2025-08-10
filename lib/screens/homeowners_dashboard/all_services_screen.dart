import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'service_details_screen.dart';


class AllServicesScreen extends StatefulWidget {
  const AllServicesScreen({super.key});

  @override
  State<AllServicesScreen> createState() => _AllServicesScreenState();
}

class _AllServicesScreenState extends State<AllServicesScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Popular services',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildServiceSection('Maintenance', [
              ServiceItem('Air Condition', 'assets/icons/ac.png'),
              ServiceItem('Electric', 'assets/icons/electric.png'),
              ServiceItem('Sliding repair', 'assets/icons/sliding.png'),
              ServiceItem('Plumber', 'assets/icons/plumbing.png'),
            ]),
            _buildServiceSection('Cleaning', [
              ServiceItem('Home Flooring', 'assets/icons/flooring.png'),
              ServiceItem('Gutter', 'assets/icons/gutter.png'),
              ServiceItem('Laundry', 'assets/icons/laundry.png'),
            ]),
            _buildServiceSection('Home Improvement', [
              ServiceItem('Drilling', 'assets/icons/drilling.png'),
              ServiceItem('Lawn', 'assets/icons/lawn.png'),
              ServiceItem('Weed control', 'assets/icons/weed.png'),
            ]),
            _buildServiceSection('Handyman Services', [
              ServiceItem('Furniture', 'assets/icons/furniture.png'),
              ServiceItem('Door', 'assets/icons/door.png'),
              ServiceItem('Shelving', 'assets/icons/shelf.png'),
            ]),
            _buildServiceSection('Painting Services', [
              ServiceItem('Interior', 'assets/icons/interior.png'),
              ServiceItem('Exterior', 'assets/icons/exterior.png'),
              ServiceItem('Wall', 'assets/icons/wall.png'),
            ]),
            _buildServiceSection('Other services', [
              ServiceItem('Dish wash', 'assets/icons/dish.png'),
              ServiceItem('Loading', 'assets/icons/loading.png'),
              ServiceItem('Cutting', 'assets/icons/cutting.png'),
              ServiceItem('Manicure', 'assets/icons/manicure.png'),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceSection(String title, List<ServiceItem> services) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.85,
          children: services.map((service) {
            return _buildServiceItem(service);
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildServiceItem(ServiceItem service) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ServiceDetailsScreen(
              serviceName: service.name,
              iconPath: service.iconPath,
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(8),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              service.iconPath,
              height: 40,
              width: 40,
            ),
            const SizedBox(height: 8),
            Text(
              service.name,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class ServiceItem {
  final String name;
  final String iconPath;

  ServiceItem(this.name, this.iconPath);
}
