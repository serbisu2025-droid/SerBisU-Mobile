import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../screens/homeowners_dashboard/home_dashboard.dart';
import '../../screens/homeowners_dashboard/all_services_screen.dart';
import '../../screens/homeowners_dashboard/all_providers.dart';
import '../../screens/homeowners_dashboard/search_screen.dart';
import '../../screens/onboarding/service_preferences_screen.dart';
import '../../screens/onboarding/app_tutorial_screen.dart';
import 'package:get_x/get.dart';

class HomeownerRegistrationSuccessScreen extends StatefulWidget {
  const HomeownerRegistrationSuccessScreen({super.key});

  @override
  State<HomeownerRegistrationSuccessScreen> createState() => _HomeownerRegistrationSuccessScreenState();
}

class _HomeownerRegistrationSuccessScreenState extends State<HomeownerRegistrationSuccessScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  
  // User data
  String _userName = '';
  List<Map<String, dynamic>> _recommendedServices = [];
  List<Map<String, dynamic>> _nearbyProviders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadUserData();
    _loadRecommendations();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.3, 1.0, curve: Curves.easeInOut),
    ));

    _animationController.forward();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (userData.exists && mounted) {
          final data = userData.data();
          if (data != null) {
            setState(() {
              _userName = '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}';
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  Future<void> _loadRecommendations() async {
    try {
      // Load popular services
      final servicesSnapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .limit(6)
          .get();

      final services = servicesSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown Service',
          'icon': data['icon'] ?? '',
          'category': data['category'] ?? 'Other',
          'description': data['description'] ?? '',
          'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
        };
      }).toList();

      // Load nearby providers
      final providersSnapshot = await FirebaseFirestore.instance
          .collection('service_providers')
          .where('status', isEqualTo: 'verified')
          .orderBy('rating', descending: true)
          .limit(4)
          .get();

      final providers = providersSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['personalInfo']?['fullName'] ?? 'Unknown',
          'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
          'rating': data['rating'] ?? 4.5,
          'profileImage': data['profileImage'] ?? '',
        };
      }).toList();

      if (mounted) {
        setState(() {
          _recommendedServices = services;
          _nearbyProviders = providers;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading recommendations: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              children: [
                const SizedBox(height: 40),
                
                // Success animation
                AnimatedBuilder(
                  animation: _scaleAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _scaleAnimation.value,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F0F7),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF003B73).withValues(alpha: 0.2),
                              blurRadius: 20,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_circle,
                          color: Color(0xFF003B73),
                          size: 90,
                        ),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 40),
                
                // Welcome message
                AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _fadeAnimation.value,
                      child: Column(
                        children: [
                          Text(
                            'Welcome to Fix Up!',
                            style: GoogleFonts.poppins(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF003B73),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _userName.isNotEmpty 
                                ? 'Hi $_userName, your account is ready!'
                                : 'Your account is ready!',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 32),
                
                // Quick start section
                AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _fadeAnimation.value,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F9FC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE6F0F7), width: 1),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.rocket_launch,
                                  color: Color(0xFF003B73),
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Let\'s Get Started!',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF003B73),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Here are some quick ways to find and book services for your home:',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                height: 1.5,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 24),
                
                // Quick actions
                AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _fadeAnimation.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Actions',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildQuickActionCard(
                            icon: UniconsLine.search,
                            title: 'Search Services',
                            subtitle: 'Find exactly what you need',
                            onTap: () => _navigateToSearch(),
                          ),
                          const SizedBox(height: 12),
                          _buildQuickActionCard(
                            icon: UniconsLine.wrench,
                            title: 'Browse All Services',
                            subtitle: 'Explore all available services',
                            onTap: () => _navigateToAllServices(),
                          ),
                          const SizedBox(height: 12),
                          _buildQuickActionCard(
                            icon: UniconsLine.users_alt,
                            title: 'Find Providers',
                            subtitle: 'Connect with verified professionals',
                            onTap: () => _navigateToAllProviders(),
                          ),
                          const SizedBox(height: 12),
                          _buildQuickActionCard(
                            icon: UniconsLine.setting,
                            title: 'Set Preferences',
                            subtitle: 'Customize your service preferences',
                            onTap: () => _navigateToPreferences(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 24),
                
                // Recommended services
                if (!_isLoading && _recommendedServices.isNotEmpty)
                  AnimatedBuilder(
                    animation: _fadeAnimation,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnimation.value,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Popular Services',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 100,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _recommendedServices.length,
                                itemBuilder: (context, index) {
                                  final service = _recommendedServices[index];
                                  return _buildServiceCard(service);
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                
                const SizedBox(height: 24),
                
                // Top providers
                if (!_isLoading && _nearbyProviders.isNotEmpty)
                  AnimatedBuilder(
                    animation: _fadeAnimation,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnimation.value,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Rated Providers',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 80,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _nearbyProviders.length,
                                itemBuilder: (context, index) {
                                  final provider = _nearbyProviders[index];
                                  return _buildProviderCard(provider);
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                
                const SizedBox(height: 32),
                
                // Main action button
                AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _fadeAnimation.value,
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => _navigateToDashboard(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                            minimumSize: const Size(double.infinity, 56),
                          ),
                          child: Text(
                            'Go to Dashboard',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 16),
                
                // Help and tutorial buttons
                AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _fadeAnimation.value,
                      child: Column(
                        children: [
                          TextButton.icon(
                            onPressed: () => _navigateToTutorial(),
                            icon: const Icon(
                              Icons.play_circle_outline,
                              size: 20,
                              color: Color(0xFF003B73),
                            ),
                            label: Text(
                              'Take a Quick Tour',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _showHelpDialog(),
                            icon: const Icon(
                              Icons.help_outline_rounded,
                              size: 20,
                              color: Color(0xFF003B73),
                            ),
                            label: Text(
                              'Need Help Getting Started?',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE6F0F7), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F0F7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: const Color(0xFF003B73),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1A1A1A),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Color(0xFF003B73),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceCard(Map<String, dynamic> service) {
    return Container(
      width: 100,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6F0F7), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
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
              color: _parseColor(service['iconBgColor'] ?? '#3b82f6'),
              shape: BoxShape.circle,
            ),
            child: _buildServiceIcon(service['icon'], service['iconBgColor']),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              service['name'],
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1A1A1A),
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    return Container(
      width: 200,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6F0F7), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F0F7),
              shape: BoxShape.circle,
            ),
                                              child: provider['profileImage'].isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            provider['profileImage'],
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return const Icon(
                                                Icons.person,
                                                color: Color(0xFF003B73),
                                                size: 20,
                                              );
                                            },
                                          ),
                                        )
                                      : const Icon(
                                          Icons.person,
                                          color: Color(0xFF003B73),
                                          size: 20,
                                        ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  provider['name'],
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A1A1A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  provider['serviceType'],
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    const Icon(
                      Icons.star,
                      color: Color(0xFFFFD700),
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      provider['rating'].toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF1A1A1A),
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
  }

  void _navigateToDashboard() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (context) => const HomeDashboard(),
      ),
      (route) => false,
    );
  }

  void _navigateToSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SearchScreen(
          allServices: [],
          allServicesMap: {},
          providers: [],
        ),
      ),
    );
  }

  void _navigateToAllServices() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AllServicesScreen(),
      ),
    );
  }

  void _navigateToAllProviders() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AllProvidersScreen(),
      ),
    );
  }

  void _navigateToPreferences() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ServicePreferencesScreen(),
      ),
    );
  }

  void _navigateToTutorial() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AppTutorialScreen(),
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Getting Started',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF003B73),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Here\'s how to get the most out of Fix Up:',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 16),
            _buildHelpItem(
              Icons.search,
              'Search for services you need',
              'Use the search bar to find specific services or browse categories.',
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              Icons.calendar_today,
              'Book appointments easily',
              'Select your preferred date and time for service appointments.',
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              Icons.message,
              'Chat with providers',
              'Communicate directly with service providers through the app.',
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              Icons.star,
              'Rate and review',
              'Share your experience to help other homeowners.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(
              'Got it!',
              style: GoogleFonts.poppins(
                color: const Color(0xFF003B73),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceIcon(String iconUrl, String? iconBgColor) {
    if (iconUrl.isEmpty) {
      // Default icon if no icon provided
      return const Icon(
        Icons.build,
        color: Color(0xFF003B73),
        size: 24,
      );
    }

    // Check if it's a network image
    if (iconUrl.startsWith('http://') || iconUrl.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          iconUrl,
          width: 24,
          height: 24,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(
              Icons.build,
              color: Color(0xFF003B73),
              size: 24,
            );
          },
        ),
      );
    } else {
      // Local asset image
      String assetPath = 'assets/icons/${iconUrl.split('/').last}';
      return ClipOval(
        child: Image.asset(
          assetPath,
          width: 24,
          height: 24,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(
              Icons.build,
              color: Color(0xFF003B73),
              size: 24,
            );
          },
        ),
      );
    }
  }

  Color _parseColor(String colorString) {
    try {
      String hexColor = colorString.startsWith('#') ? colorString : '#$colorString';
      return Color(int.parse(hexColor.replaceAll('#', ''), radix: 16) + 0xFF000000);
    } catch (e) {
      return const Color(0xFF3B82F6);
    }
  }

  Widget _buildHelpItem(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 20,
          color: const Color(0xFF003B73),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
              Text(
                description,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
