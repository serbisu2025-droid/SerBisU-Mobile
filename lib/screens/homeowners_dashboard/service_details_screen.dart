import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:unicons/unicons.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shimmer/shimmer.dart';
import 'provider_details_screen.dart';

class ServiceDetailsScreen extends StatefulWidget {
  final String serviceName;
  final String iconPath;

  const ServiceDetailsScreen({
    super.key,
    required this.serviceName,
    required this.iconPath,
  });

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _providers = [];
  
  final Map<String, String> _serviceDescriptions = {
    'Air Condition': 'Professional air conditioning installation, maintenance, repair, and cleaning services for residential and commercial properties.',
    'Plumbing': 'Expert plumbing services including installation, repair of pipes, fixtures, and drainage systems. 24/7 emergency services available.',
    'Plumber': 'Expert plumbing services including installation, repair of pipes, fixtures, and drainage systems. 24/7 emergency services available.',
    'Electrical': 'Certified electricians for installation, maintenance, and repair of electrical systems, wiring, lighting, and more.',
    'Electric': 'Certified electricians for installation, maintenance, and repair of electrical systems, wiring, lighting, and more.',
    'Cleaning': 'Professional cleaning services for homes and businesses, including deep cleaning, regular maintenance, and specialized services.',
    'Painting': 'Interior and exterior painting services with premium quality paints and professional finish for residential and commercial spaces.',
    'Carpentry': 'Skilled carpentry services including custom furniture, cabinets, shelving, repairs, and woodworking projects.',
    'Furniture': 'Furniture assembly, repair, restoration, and custom furniture services for homes and businesses.',
    'Door': 'Installation, repair, and maintenance of all types of doors including interior, exterior, sliding, and security doors.',
    'Shelving': 'Custom shelving solutions, installation, and repairs for residential and commercial spaces.',
    'Interior': 'Professional interior painting services with premium quality paints and perfect finish.',
    'Exterior': 'Expert exterior painting services for homes and commercial buildings with weather-resistant paints.',
    'Wall': 'Wall painting, texturing, wallpaper installation, and decorative wall treatments.',
    'Dish wash': 'Professional dishwasher installation, repair, and maintenance services.',
    'Loading': 'Professional moving and loading services for homes and businesses.',
    'Cutting': 'Precision cutting services for various materials, including wood, metal, glass, and more.',
    'Drilling': 'Professional drilling services for walls, concrete, metal, and other materials.',
    'Lawn': 'Complete lawn care services including mowing, edging, fertilizing, and maintenance.',
    'Weed control': 'Professional weed control and prevention services for lawns and gardens.',
    'Home Flooring': 'Professional flooring installation, repair, and maintenance services for various flooring types.',
    'Gutter': 'Gutter installation, repair, cleaning, and maintenance services.',
    'Laundry': 'Professional laundry and dry cleaning services with pickup and delivery options.',
    'Sliding repair': 'Repair and maintenance services for sliding doors, windows, and other sliding mechanisms.',
    'Manicure': 'Professional nail care and manicure services including cuticle care, nail shaping, polishing, and hand massages.',
  };

  @override
  void initState() {
    super.initState();
    _loadProviders();
  }

  Future<void> _loadProviders() async {
    setState(() => _isLoading = true);
    
    try {
      // Query Firestore for service providers offering this service
      final querySnapshot = await FirebaseFirestore.instance
          .collection('service_providers')
          .where('services', arrayContains: widget.serviceName)
          .get();
      
      final providers = querySnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['personalInfo']?['fullName'] ?? 'Unknown',
          'businessName': data['businessInfo']?['businessName'] ?? 'Unknown',
          'profileImage': data['profileImage'] ?? '',
          'rating': data['rating'] ?? 4.5,
          'price': data['priceRate']?['baseRate']?.toString() ?? '0',
          'priceType': data['priceRate']?['rateType'] ?? 'Per Hour',
          'experience': data['serviceInfo']?['experience'] ?? '0-1 years',
        };
      }).toList();
      
      setState(() => _providers = providers);
    } catch (e) {
      debugPrint('Error loading providers: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get service description
    final description = _serviceDescriptions[widget.serviceName] ?? 
        'Professional ${widget.serviceName.toLowerCase()} services for homes and businesses.';
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.serviceName,
          style: GoogleFonts.poppins(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? _buildLoadingShimmer()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Service header with icon
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF003B73).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Image.asset(
                            widget.iconPath,
                            width: 32,
                            height: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.serviceName,
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                description,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Service providers section
                  Text(
                    'Available Service Providers',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  _providers.isEmpty
                      ? _buildNoProvidersMessage()
                      : _buildProvidersList(),
                ],
              ),
            ),
    );
  }
  
  Widget _buildNoProvidersMessage() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Column(
          children: [
            Icon(
              UniconsLine.user_exclamation,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No providers available',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'There are currently no service providers offering this service in your area.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildProvidersList() {
    return AnimationLimiter(
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _providers.length,
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) {
          final provider = _providers[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 375),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final currentContext = context;
                        try {
                          // Get complete provider data
                          final doc = await FirebaseFirestore.instance
                              .collection('service_providers')
                              .doc(provider['id'])
                              .get();
                          
                          if (doc.exists && mounted && currentContext.mounted) {
                            final data = doc.data()!;
                            
                            Navigator.push(
                              currentContext,
                              MaterialPageRoute(
                                builder: (context) => ProviderDetailsScreen(
                                  provider: {
                                    'uid': provider['id'],
                                    'name': provider['name'],
                                    'serviceType': widget.serviceName,
                                    'profileImage': provider['profileImage'],
                                    'rating': provider['rating'],
                                    'serviceInfo': data['serviceInfo'] ?? {},
                                    'skills': List<String>.from(data['skills'] ?? []),
                                    'experience': provider['experience'],
                                    'priceRate': data['priceRate'] ?? {},
                                    'location': data['location'] ?? {},
                                    'businessInfo': data['businessInfo'] ?? {},
                                    'orders': data['orders'] ?? 0,
                                    'gallery': data['gallery'] ?? [],
                                  },
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          debugPrint('Error navigating to provider details: $e');
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: const Color(0xFF003B73).withValues(alpha: 0.1),
                              backgroundImage: provider['profileImage'].isNotEmpty
                                  ? NetworkImage(provider['profileImage'])
                                  : null,
                              child: provider['profileImage'].isEmpty
                                  ? Icon(
                                      UniconsLine.user,
                                      color: const Color(0xFF003B73),
                                      size: 28,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    provider['name'],
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    provider['businessName'],
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.star,
                                              size: 14,
                                              color: Color(0xFFFFD700),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              provider['rating'].toStringAsFixed(1),
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'P${provider['price']} ${provider['priceType']}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black87,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: Color(0xFF003B73),
                              ),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildLoadingShimmer() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service header shimmer
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Icon container shimmer
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Service name shimmer
                        Container(
                          width: 200,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Description shimmer
                        Container(
                          width: double.infinity,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 250,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Section title shimmer
            Container(
              width: 200,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            
            // Provider list shimmer
            ...List.generate(3, (index) => Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Profile image shimmer
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Name shimmer
                        Container(
                          width: 150,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Business name shimmer
                        Container(
                          width: 120,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Rating and price shimmer
                        Row(
                          children: [
                            Container(
                              width: 60,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 100,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Arrow icon shimmer
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
} 