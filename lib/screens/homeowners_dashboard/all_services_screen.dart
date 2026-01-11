import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'service_details_screen.dart';
import 'package:get/get.dart';

class AllServicesScreen extends StatefulWidget {
  final String? selectedCategory;

  const AllServicesScreen({super.key, this.selectedCategory});

  @override
  State<AllServicesScreen> createState() => _AllServicesScreenState();
}

class _AllServicesScreenState extends State<AllServicesScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;
  Map<String, List<ServiceItem>> _servicesByCategory = {};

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

    // Load services from Firebase
    _loadServices();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadServices() async {
    setState(() => _isLoading = true);

    // Debug: Log the selected category
    debugPrint(
        'Loading services with selected category: ${widget.selectedCategory}');

    try {
      // Fetch services from Firestore
      final QuerySnapshot snapshot = await _firestore
          .collection('services')
          .where('active', isEqualTo: true) // Only fetch active services
          .get();

      if (snapshot.docs.isNotEmpty) {
        // Group services by category
        final Map<String, List<ServiceItem>> servicesByCategory = {};

        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final category = data['category'] ?? 'Other services';
          final name = data['name'] ?? '';
          final iconUrl = data['icon'] ?? '';
          final description = data['description'] ?? '';

          // If a specific category is selected, only process services from that category
          if (widget.selectedCategory != null &&
              category != widget.selectedCategory) {
            debugPrint(
                'Skipping service "$name" from category "$category" (not matching selected category "${widget.selectedCategory}")');
            continue;
          }

          if (name.isNotEmpty) {
            if (!servicesByCategory.containsKey(category)) {
              servicesByCategory[category] = [];
            }

            // Check if the iconUrl is valid
            bool isValidUrl = iconUrl.isNotEmpty &&
                (iconUrl.startsWith('http://') ||
                    iconUrl.startsWith('https://'));

            // If the URL is not valid or if it's a Firebase Storage URL, handle accordingly
            String iconPath;
            if (isValidUrl) {
              // For network URLs, use as is
              iconPath = iconUrl;
            } else if (iconUrl.isNotEmpty) {
              // For local assets, ensure they exist in the assets folder
              iconPath = 'assets/icons/${iconUrl.split('/').last}';
            } else {
              // Default icon if no icon provided
              iconPath = 'assets/icons/service_default.png';
            }

            // Create a service item with id and description
            servicesByCategory[category]!.add(
              ServiceItem(
                name,
                iconPath,
                isNetworkImage: isValidUrl,
                id: doc.id,
                description: description,
                iconBgColor: data['iconBgColor'] ?? '#3b82f6',
              ),
            );
          }
        }

        setState(() {
          _servicesByCategory = servicesByCategory;
          _isLoading = false;
        });

        // Cache services for offline use
        _cacheServices(servicesByCategory);
      } else {
        // If no services found in Firebase, use fallback hardcoded services
        _loadFallbackServices();
      }
    } catch (e) {
      debugPrint('Error loading services: $e');
      // Try to load from cache first
      final cachedServices = await _loadCachedServices();
      if (cachedServices != null && cachedServices.isNotEmpty) {
        setState(() {
          _servicesByCategory = cachedServices;
          _isLoading = false;
        });
      } else {
        // If cache fails, load fallback services
        _loadFallbackServices();
      }
    }
  }

  // Cache services for offline use
  Future<void> _cacheServices(Map<String, List<ServiceItem>> services) async {
    try {
      // Convert services to a format that can be stored in SharedPreferences
      final Map<String, List<Map<String, dynamic>>> serializableServices = {};

      services.forEach((category, items) {
        serializableServices[category] = items
            .map((item) => {
                  'name': item.name,
                  'iconPath': item.iconPath,
                  'isNetworkImage': item.isNetworkImage,
                  'id': item.id ?? '',
                  'description': item.description ?? '',
                  'iconBgColor': item.iconBgColor ?? '#3b82f6',
                })
            .toList();
      });

      // Store in shared preferences as JSON
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'cached_services', jsonEncode(serializableServices));
      debugPrint('Services cached successfully');
    } catch (e) {
      debugPrint('Error caching services: $e');
    }
  }

  // Load services from cache
  Future<Map<String, List<ServiceItem>>?> _loadCachedServices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString('cached_services');

      if (cachedData != null) {
        final Map<String, dynamic> decoded = jsonDecode(cachedData);
        final Map<String, List<ServiceItem>> result = {};

        decoded.forEach((category, items) {
          if (items is List) {
            result[category] = items.map((item) {
              return ServiceItem(
                item['name'],
                item['iconPath'],
                isNetworkImage: item['isNetworkImage'] ?? false,
                id: item['id'],
                description: item['description'] ?? '',
                iconBgColor: item['iconBgColor'] ?? '#3b82f6',
              );
            }).toList();
          }
        });

        debugPrint('Loaded services from cache');
        return result;
      }
      return null;
    } catch (e) {
      debugPrint('Error loading cached services: $e');
      return null;
    }
  }

  void _loadFallbackServices() {
    // Show empty state instead of hardcoded services
    setState(() {
      _servicesByCategory = {};
      _isLoading = false;
    });

    // Try to load from cache one more time as last resort
    _loadCachedServices().then((cachedServices) {
      if (cachedServices != null && cachedServices.isNotEmpty) {
        setState(() {
          _servicesByCategory = cachedServices;
        });
      }
    });

    // Log the error for analytics
    try {
      FirebaseFirestore.instance.collection('logs').add({
        'type': 'error',
        'message': 'Failed to load services from Firestore',
        'timestamp': FieldValue.serverTimestamp(),
        'component': 'AllServicesScreen',
      });
    } catch (e) {
      // Silently handle logging error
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          widget.selectedCategory != null
              ? '${widget.selectedCategory} Services'
              : 'Popular services',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            onPressed: _loadServices,
            tooltip: 'Refresh services',
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingState()
          : FadeTransition(
              opacity: _fadeAnimation,
              child: _buildServicesList(),
            ),
    );
  }

  Widget _buildLoadingState() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(6, (index) => _buildLoadingSection()),
    );
  }

  Widget _buildLoadingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category title skeleton
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            width: 120,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
            margin: const EdgeInsets.only(bottom: 16),
          ),
        ),
        // Services grid skeleton
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.85,
          children: List.generate(6, (index) => _buildLoadingServiceItem()),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildLoadingServiceItem() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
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
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServicesList() {
    if (_servicesByCategory.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.build,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              widget.selectedCategory != null
                  ? 'No services found in ${widget.selectedCategory}'
                  : 'No services available',
              style: GoogleFonts.poppins(
                fontSize: 18,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.selectedCategory != null
                  ? 'No services have been added to this category yet'
                  : 'Services will appear here once they are added',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadServices,
              icon: const Icon(Icons.refresh),
              label: Text(
                'Refresh',
                style: GoogleFonts.poppins(),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF003B73),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Show category filter header if a category is selected
        if (widget.selectedCategory != null) _buildCategoryFilterHeader(),
        // Services sections
        ..._servicesByCategory.entries.map((entry) {
          return _buildServiceSection(entry.key, entry.value);
        }),
      ],
    );
  }

  Widget _buildCategoryFilterHeader() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF003B73).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF003B73).withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.filter_list,
            color: const Color(0xFF003B73),
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Showing services from: ${widget.selectedCategory}',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF003B73),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AllServicesScreen(),
                ),
              );
            },
            child: Text(
              'Clear Filter',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF003B73),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceSection(String title, List<ServiceItem> services) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 20),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(0xFF003B73),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 20,
          crossAxisSpacing: 20,
          childAspectRatio: 0.9,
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
                isNetworkImage: service.isNetworkImage,
              ),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 4),
                spreadRadius: 0,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: service.iconBgColor != null
                        ? _parseColor(service.iconBgColor!)
                        : const Color(0xFF3B82F6),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: service.isNetworkImage
                      ? ClipOval(
                          child: Image.network(
                            service.iconPath,
                            height: 32,
                            width: 32,
                            fit: BoxFit.cover,
                            cacheHeight: 64,
                            cacheWidth: 64,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.build,
                                size: 20,
                                color: Colors.white,
                              );
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              );
                            },
                          ),
                        )
                      : ClipOval(
                          child: Image.asset(
                            service.iconPath,
                            height: 32,
                            width: 32,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.handyman,
                                size: 20,
                                color: Colors.white,
                              );
                            },
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      service.name,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                        height: 1.2,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  // Helper method to parse hex color string to Color
  Color _parseColor(String colorString) {
    try {
      // Remove # if present
      String hexColor =
          colorString.startsWith('#') ? colorString : '#$colorString';
      // Parse hex color
      return Color(
          int.parse(hexColor.replaceAll('#', ''), radix: 16) + 0xFF000000);
    } catch (e) {
      // Return default blue color if parsing fails
      return const Color(0xFF3B82F6);
    }
  }
}

class ServiceItem {
  final String name;
  final String iconPath;
  final bool isNetworkImage;
  final String? id;
  final String? description;
  final List<String>? skills;
  final String? category;
  final String? iconBgColor;

  ServiceItem(
    this.name,
    this.iconPath, {
    this.isNetworkImage = false,
    this.id,
    this.description,
    this.skills,
    this.category,
    this.iconBgColor,
  });
}
