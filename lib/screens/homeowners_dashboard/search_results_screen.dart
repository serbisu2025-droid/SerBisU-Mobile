import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'provider_details_screen.dart';
import 'service_details_screen.dart';

class SearchResultsScreen extends StatefulWidget {
  final String searchQuery;
  final List<Map<String, dynamic>> providers;

  const SearchResultsScreen({
    super.key,
    required this.searchQuery,
    required this.providers,
  });

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _filteredProviders = [];
  List<String> _matchedServices = [];

  // Add list of all available services and icons for displaying in search results
  final Map<String, String> _serviceIcons = {
    'Plumber': 'assets/icons/plumbing.png',
    'Electric': 'assets/icons/electrical.png',
    'Cleaning': 'assets/icons/cleaning.png',
    'Painting': 'assets/icons/painting.png',
    'Carpentry': 'assets/icons/carpentry.png',
    'Home Flooring': 'assets/icons/flooring.png',
    'Gutter': 'assets/icons/gutter.png',
    'Laundry': 'assets/icons/laundry.png',
    'Drilling': 'assets/icons/drilling.png',
    'Lawn': 'assets/icons/lawn.png',
    'Weed control': 'assets/icons/weed.png',
    'Furniture': 'assets/icons/furniture.png',
    'Door': 'assets/icons/door.png',
    'Shelving': 'assets/icons/shelf.png',
    'Air Condition': 'assets/icons/ac.png',
    'Sliding repair': 'assets/icons/sliding.png',
    'Interior': 'assets/icons/interior.png',
    'Exterior': 'assets/icons/exterior.png',
    'Wall': 'assets/icons/wall.png',
    'Dish wash': 'assets/icons/dish.png',
    'Loading': 'assets/icons/loading.png',
    'Cutting': 'assets/icons/cutting.png',
  };

  @override
  void initState() {
    super.initState();
    _searchProviders();
  }

  Future<void> _searchProviders() async {
    setState(() => _isLoading = true);

    try {
      // First search for service providers directly from Firestore with matching service types
      final querySnapshot = await FirebaseFirestore.instance
          .collection('service_providers')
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
          'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
          'services': data['services'] ?? [],
          'skills': data['skills'] ?? [],
        };
      }).toList();

      // Filter providers based on search query
      final List<Map<String, dynamic>> filteredProviders = [];
      final List<String> matchedServices = [];
      final query = widget.searchQuery.toLowerCase();

      // First look for matching services in our service list
      for (var service in _serviceIcons.keys) {
        if (service.toLowerCase().contains(query)) {
          matchedServices.add(service);
        }
      }

      // Then check each provider
      for (final provider in providers) {
        // Check if provider name contains search query
        final name = provider['name'].toString().toLowerCase();
        final businessName = provider['businessName'].toString().toLowerCase();
        final serviceType = provider['serviceType'].toString().toLowerCase();
        
        // Check if services contain the search query
        final services = List<String>.from(provider['services'] ?? []);
        final skills = List<String>.from(provider['skills'] ?? []);
        
        bool matchesService = false;
        for (final service in services) {
          if (service.toLowerCase().contains(query)) {
            matchesService = true;
            if (!matchedServices.contains(service)) {
              matchedServices.add(service);
            }
          }
        }
        
        // Check if skills contain the search query
        bool matchesSkill = false;
        for (final skill in skills) {
          if (skill.toLowerCase().contains(query)) {
            matchesSkill = true;
          }
        }
        
        // Add provider to filtered list if matches any criteria
        if (name.contains(query) || 
            businessName.contains(query) || 
            serviceType.contains(query) ||
            matchesService ||
            matchesSkill) {
          filteredProviders.add(provider);
        }
      }

      setState(() {
        _filteredProviders = filteredProviders;
        _matchedServices = matchedServices;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error searching providers: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Search: "${widget.searchQuery}"',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),
      body: _isLoading
          ? _buildSkeletonUI()
          : _filteredProviders.isEmpty && _matchedServices.isEmpty
              ? _buildNoResultsMessage()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_matchedServices.isNotEmpty) ...[
                        _buildSectionHeader('Matching Services'),
                        _buildMatchedServicesList(),
                        const SizedBox(height: 16),
                      ],
                      if (_filteredProviders.isNotEmpty) ...[
                        _buildSectionHeader(
                            'Found ${_filteredProviders.length} Service Provider${_filteredProviders.length != 1 ? 's' : ''}'),
                        const SizedBox(height: 16),
                        _buildProvidersList(),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildSkeletonUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Services section skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 150,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.0,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: 6,
                  itemBuilder: (context, index) {
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 60,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 32),
          
          // Providers section skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 200,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 16),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 3,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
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
                                Container(
                                  width: 120,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 100,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 12),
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
                                      width: 80,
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
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsMessage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No results found',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'We couldn\'t find any service providers matching "${widget.searchQuery}"',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF003B73),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Try a different search',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildMatchedServicesList() {
    return Container(
      padding: const EdgeInsets.only(bottom: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          childAspectRatio: 1.0,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _matchedServices.length,
        itemBuilder: (context, index) {
          final service = _matchedServices[index];
          final iconPath = _serviceIcons[service] ?? 'assets/icons/service_default.png';
          
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ServiceDetailsScreen(
                    serviceName: service,
                    iconPath: iconPath,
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
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset(
                      iconPath,
                      width: 32,
                      height: 32,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.handyman,
                          size: 32,
                          color: const Color(0xFF003B73),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      service,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProvidersList() {
    return AnimationLimiter(
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _filteredProviders.length,
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) {
          final provider = _filteredProviders[index];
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
                                    'serviceType': provider['serviceType'],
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
                          // Silently handle error
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.grey[200],
                              backgroundImage: provider['profileImage'].isNotEmpty
                                  ? NetworkImage(provider['profileImage'])
                                  : const AssetImage('assets/default_profile.png') 
                                      as ImageProvider,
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
                                    mainAxisSize: MainAxisSize.min,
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
                                                color: Colors.black87,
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
} 