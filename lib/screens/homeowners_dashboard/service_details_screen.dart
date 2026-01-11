import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:unicons/unicons.dart';
import 'package:get/get.dart';
import '../../app/routes/app_routes.dart';

class ServiceDetailsScreen extends StatefulWidget {
  final String? serviceName;
  final String? iconPath;
  final bool? isNetworkImage;
  final String? serviceId;
  final String? description;

  const ServiceDetailsScreen({
    super.key,
    this.serviceName,
    this.iconPath,
    this.isNetworkImage,
    this.serviceId,
    this.description,
  });

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  bool _isLoadingProviders = true;
  List<Map<String, dynamic>> _providers = [];
  bool _isLoadingDescription = true;

  late String _serviceName;
  late String _iconPath;
  late bool _isNetworkImage;
  String? _serviceDescription;

  @override
  void initState() {
    super.initState();
    // Get arguments from GetX or use widget parameters
    final args = Get.arguments as Map<String, dynamic>?;
    _serviceName = args?['serviceName'] ?? widget.serviceName ?? '';
    _iconPath = args?['iconPath'] ?? widget.iconPath ?? '';
    _isNetworkImage = args?['isNetworkImage'] ?? widget.isNetworkImage ?? false;
    _loadProvidersForService();
    _loadServiceDescription();
  }

  Map<String, dynamic>? _getPriceRateForService(
      Map<String, dynamic> providerData, String serviceName) {
    try {
      final dynamic sp = providerData['servicePricing'];
      if (sp is Map<String, dynamic>) {
        final dynamic entry = sp[serviceName];
        if (entry is Map<String, dynamic>) {
          final dynamic baseRateAny = entry['baseRate'];
          double? baseRate;
          if (baseRateAny is num) {
            baseRate = baseRateAny.toDouble();
          } else if (baseRateAny is String) {
            baseRate = double.tryParse(baseRateAny);
          }
          final String rateType = (entry['rateType'] as String?) ??
              (providerData['priceRate']?['rateType'] as String? ?? 'Per Hour');
          if (baseRate != null) {
            return {
              'baseRate': baseRate,
              'rateType': rateType,
            };
          }
        }
      }
    } catch (_) {}

    final dynamic fallback = providerData['priceRate'];
    if (fallback is Map<String, dynamic>) {
      final dynamic baseRateAny = fallback['baseRate'];
      double? baseRate;
      if (baseRateAny is num) {
        baseRate = baseRateAny.toDouble();
      } else if (baseRateAny is String) {
        baseRate = double.tryParse(baseRateAny);
      }
      final String rateType = (fallback['rateType'] as String?) ?? 'Per Hour';
      if (baseRate != null) {
        return {
          'baseRate': baseRate,
          'rateType': rateType,
        };
      }
    }
    return null;
  }

  Future<void> _loadProvidersForService() async {
    setState(() {
      _isLoadingProviders = true;
    });

    try {
      // Build a merged set of providers that match by primary serviceType OR services array
      final Map<String, Map<String, dynamic>> idToProvider = {};

      // Query A: primary service type in nested serviceInfo
      final QuerySnapshot queryA = await FirebaseFirestore.instance
          .collection('service_providers')
          .where('status', isEqualTo: 'verified')
          .where('serviceInfo.serviceType', isEqualTo: _serviceName)
          .get();

      for (var doc in queryA.docs) {
        final data = doc.data() as Map<String, dynamic>;
        idToProvider[doc.id] = {
          'id': doc.id,
          'name': data['personalInfo']?['fullName'] ?? 'Unknown',
          'serviceType': data['serviceInfo']?['serviceType'] ?? _serviceName,
          'profileImage': data['profileImage'] ?? '',
          'rating': (data['rating'] ?? 0).toDouble(),
          'isVerified': data['status'] == 'verified',
          'location': data['location'] ?? {},
          'personalInfo': data['personalInfo'] ?? {},
          'serviceInfo': data['serviceInfo'] ?? {},
          'servicePricing': data['servicePricing'] ?? {},
          'priceRate': _getPriceRateForService(data, _serviceName),
        };
      }

      // Query B: top-level serviceType (kept for compatibility)
      try {
        final QuerySnapshot queryB = await FirebaseFirestore.instance
            .collection('service_providers')
            .where('status', isEqualTo: 'verified')
            .where('serviceType', isEqualTo: _serviceName)
            .get();
        for (var doc in queryB.docs) {
          final data = doc.data() as Map<String, dynamic>;
          idToProvider.putIfAbsent(
              doc.id,
              () => {
                    'id': doc.id,
                    'name': data['personalInfo']?['fullName'] ?? 'Unknown',
                    'serviceType':
                        data['serviceInfo']?['serviceType'] ?? _serviceName,
                    'profileImage': data['profileImage'] ?? '',
                    'rating': (data['rating'] ?? 0).toDouble(),
                    'isVerified': data['status'] == 'verified',
                    'location': data['location'] ?? {},
                    'personalInfo': data['personalInfo'] ?? {},
                    'serviceInfo': data['serviceInfo'] ?? {},
                    'servicePricing': data['servicePricing'] ?? {},
                    'priceRate': _getPriceRateForService(data, _serviceName),
                  });
        }
      } catch (_) {}

      // Query C: services array contains this service name (providers offering multiple services)
      try {
        final QuerySnapshot queryC = await FirebaseFirestore.instance
            .collection('service_providers')
            .where('status', isEqualTo: 'verified')
            .where('services', arrayContains: _serviceName)
            .get();
        for (var doc in queryC.docs) {
          final data = doc.data() as Map<String, dynamic>;
          idToProvider.putIfAbsent(
              doc.id,
              () => {
                    'id': doc.id,
                    'name': data['personalInfo']?['fullName'] ?? 'Unknown',
                    'serviceType':
                        data['serviceInfo']?['serviceType'] ?? _serviceName,
                    'profileImage': data['profileImage'] ?? '',
                    'rating': (data['rating'] ?? 0).toDouble(),
                    'isVerified': data['status'] == 'verified',
                    'location': data['location'] ?? {},
                    'personalInfo': data['personalInfo'] ?? {},
                    'serviceInfo': data['serviceInfo'] ?? {},
                    'servicePricing': data['servicePricing'] ?? {},
                    'priceRate': _getPriceRateForService(data, _serviceName),
                  });
        }
      } catch (_) {}

      final List<Map<String, dynamic>> loaded = idToProvider.values.toList();

      if (mounted) {
        setState(() {
          _providers = loaded;
          _isLoadingProviders = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _providers = [];
          _isLoadingProviders = false;
        });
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
                Color(0xFF1e40af),
                Color(0xFF3b82f6),
              ],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          _serviceName,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Service header with icon
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Service icon
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _buildServiceIcon(),
                    ),
                    const SizedBox(height: 16),
                    // Service name
                    Text(
                      _serviceName,
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (!_isLoadingDescription &&
                        (_serviceDescription != null &&
                            _serviceDescription!.trim().isNotEmpty)) ...[
                      const SizedBox(height: 8),
                      Text(
                        _serviceDescription!,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey[700],
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ]
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Service providers section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Service Providers',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildProvidersList(),
              ),

              // Removed Book Now button
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceIcon() {
    if (_isNetworkImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          _iconPath,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildFallbackIcon();
          },
        ),
      );
    } else {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          _iconPath,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildFallbackIcon();
          },
        ),
      );
    }
  }

  Widget _buildFallbackIcon() {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.handyman,
        size: 30,
        color: Colors.grey[600],
      ),
    );
  }

  Future<void> _loadServiceDescription() async {
    // If description is already provided, use it
    final description = widget.description ??
        (Get.arguments as Map<String, dynamic>?)?['description'];
    if (description != null && description.toString().trim().isNotEmpty) {
      setState(() {
        _serviceDescription = description.toString();
        _isLoadingDescription = false;
      });
      return;
    }

    setState(() {
      _isLoadingDescription = true;
    });

    try {
      Map<String, dynamic>? serviceData;

      // Prefer fetching by ID if available for accuracy
      if (widget.serviceId != null && widget.serviceId!.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('services')
            .doc(widget.serviceId)
            .get();
        if (doc.exists) {
          serviceData = doc.data();
        }
      }

      // Fallback: query by service name if ID was not provided or not found
      if (serviceData == null) {
        final query = await FirebaseFirestore.instance
            .collection('services')
            .where('name', isEqualTo: _serviceName)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          serviceData = query.docs.first.data();
        }
      }

      if (mounted) {
        setState(() {
          _serviceDescription = serviceData != null
              ? (serviceData['description'] as String?)
              : null;
          _isLoadingDescription = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingDescription = false;
        });
      }
    }
  }

  Widget _buildProvidersList() {
    if (_isLoadingProviders) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SizedBox(
            height: 28,
            width: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.grey[700]!),
            ),
          ),
        ),
      );
    }

    if (_providers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No service providers available',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Service providers will appear here once they are added',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[500],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children:
          _providers.map((provider) => _buildProviderCard(provider)).toList(),
    );
  }

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final String name = provider['name'] ?? 'Unknown';
    final String serviceType = provider['serviceType'] ?? _serviceName;
    final String profileImage = provider['profileImage'] ?? '';
    final double rating = (provider['rating'] ?? 0).toDouble();
    final bool isVerified = provider['isVerified'] == true;
    final String address = provider['location']?['address'] ??
        provider['personalInfo']?['address'] ??
        'Address not specified';
    final Map<String, dynamic>? priceRate =
        provider['priceRate'] as Map<String, dynamic>?;

    String formatPrice(Map<String, dynamic>? pr) {
      if (pr == null) return 'Price not set';
      final dynamic br = pr['baseRate'];
      double? base;
      if (br is num) base = br.toDouble();
      if (br is String) base = double.tryParse(br);
      final String rt = (pr['rateType'] as String?) ?? 'Per Hour';
      if (base == null) return 'Price not set';
      return 'P${base.toStringAsFixed(2)} · $rt';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: Colors.grey[200],
          backgroundImage:
              profileImage.isNotEmpty ? NetworkImage(profileImage) : null,
          child: profileImage.isEmpty
              ? Icon(UniconsLine.user, color: Colors.white)
              : null,
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isVerified) ...[
              const SizedBox(width: 6),
              const Icon(Icons.verified, color: Color(0xFF3b82f6), size: 18),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              serviceType,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey[700],
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.payments, size: 16, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  formatPrice(priceRate),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.green[700],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.star, color: Color(0xFFFFD700), size: 16),
                const SizedBox(width: 4),
                Text(
                  rating.toStringAsFixed(1),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.location_on, size: 14, color: Colors.grey),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    address,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: () async {
          try {
            // Try to fetch complete provider document to ensure required fields like uid are present
            final String providerId = provider['id'] as String? ?? '';
            Map<String, dynamic> providerDetails = {
              'uid': providerId,
              'name': provider['name'] ?? 'Unknown',
              'serviceType': provider['serviceType'] ?? _serviceName,
              'profileImage': provider['profileImage'] ?? '',
              'rating': provider['rating'] ?? 0.0,
              'isVerified': provider['isVerified'] ?? false,
              'location': provider['location'] ?? {},
              'personalInfo': provider['personalInfo'] ?? {},
              'serviceInfo': provider['serviceInfo'] ?? {},
              'orders': 0,
              'gallery': const [],
              'servicePricing': provider['servicePricing'] ?? {},
              'priceRate': provider['priceRate'],
            };

            if (providerId.isNotEmpty) {
              try {
                final doc = await FirebaseFirestore.instance
                    .collection('service_providers')
                    .doc(providerId)
                    .get();
                if (doc.exists) {
                  final data = doc.data() ?? {};
                  providerDetails = {
                    'uid': providerId,
                    'name': data['personalInfo']?['fullName'] ??
                        providerDetails['name'],
                    'serviceType': data['serviceInfo']?['serviceType'] ??
                        providerDetails['serviceType'],
                    'profileImage':
                        data['profileImage'] ?? providerDetails['profileImage'],
                    'rating': data['rating'] ?? providerDetails['rating'],
                    'serviceInfo':
                        data['serviceInfo'] ?? providerDetails['serviceInfo'],
                    'skills': List<String>.from(data['skills'] ?? const []),
                    'experience':
                        data['serviceInfo']?['experience'] ?? '0-1 years',
                    'priceRate': _getPriceRateForService(data, _serviceName) ??
                        data['priceRate'],
                    'servicePricing': data['servicePricing'] ??
                        providerDetails['servicePricing'] ??
                        {},
                    'location': data['location'] ?? providerDetails['location'],
                    'personalInfo':
                        data['personalInfo'] ?? providerDetails['personalInfo'],
                    'businessInfo': data['businessInfo'] ?? {},
                    'orders': data['orders'] ?? 0,
                    'gallery': data['gallery'] ?? const [],
                    'isVerified': data['status'] == 'verified',
                  };
                }
              } catch (_) {}
            }

            if (!mounted) return;
            Get.toNamed(
              AppRoutes.providerDetails,
              arguments: providerDetails,
            );
          } catch (_) {
            // As a last resort, navigate with minimal safe data
            if (!mounted) return;
            Get.toNamed(
              AppRoutes.providerDetails,
              arguments: {
                'uid': provider['id'] ?? '',
                'name': provider['name'] ?? 'Unknown',
                'serviceType': provider['serviceType'] ?? _serviceName,
                'profileImage': provider['profileImage'] ?? '',
                'rating': provider['rating'] ?? 0.0,
                'location': provider['location'] ?? {},
                'isVerified': provider['isVerified'] ?? false,
                'servicePricing': provider['servicePricing'] ?? {},
                'priceRate': provider['priceRate'],
              },
            );
          }
        },
      ),
    );
  }
}
