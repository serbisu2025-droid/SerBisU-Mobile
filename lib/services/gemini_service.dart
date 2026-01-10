import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class GeminiService {
  static const String apiKey = 'AIzaSyACPI7f97UzaT6beGz8VzEnJ8cQRy6Fs2Q';
  late final GenerativeModel _model;
  late final ChatSession _chat;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Service categories from the app
  final Map<String, List<String>> serviceCategories = {
    'Maintenance': [
      'Air Condition',
      'Electric',
      'Sliding repair',
      'Plumber',
    ],
    'Cleaning': [
      'Home Flooring',
      'Gutter',
      'Laundry',
    ],
    'Home Improvement': [
      'Drilling',
      'Lawn',
      'Weed control',
    ],
    'Handyman Services': [
      'Furniture',
      'Carpentry',
      'Door',
      'Shelving',
    ],
    'Painting Services': [
      'Interior',
      'Exterior',
      'Wall',
    ],
    'Other services': [
      'Dish wash',
      'Loading',
      'Cutting',
    ],
  };

  // Service descriptions from the app
  final Map<String, String> _serviceDescriptions = {
    'Air Condition':
        'Professional air conditioning installation, maintenance, repair, and cleaning services for residential and commercial properties.',
    'Plumbing':
        'Expert plumbing services including installation, repair of pipes, fixtures, and drainage systems. 24/7 emergency services available.',
    'Plumber':
        'Expert plumbing services including installation, repair of pipes, fixtures, and drainage systems. 24/7 emergency services available.',
    'Electrical':
        'Certified electricians for installation, maintenance, and repair of electrical systems, wiring, lighting, and more.',
    'Electric':
        'Certified electricians for installation, maintenance, and repair of electrical systems, wiring, lighting, and more.',
    'Cleaning':
        'Professional cleaning services for homes and businesses, including deep cleaning, regular maintenance, and specialized services.',
    'Painting':
        'Interior and exterior painting services with premium quality paints and professional finish for residential and commercial spaces.',
    'Carpentry':
        'Skilled carpentry services including custom furniture, cabinets, shelving, repairs, and woodworking projects.',
    'Furniture':
        'Furniture assembly, repair, restoration, and custom furniture services for homes and businesses.',
    'Door':
        'Installation, repair, and maintenance of all types of doors including interior, exterior, sliding, and security doors.',
    'Shelving':
        'Custom shelving solutions, installation, and repairs for residential and commercial spaces.',
    'Interior':
        'Professional interior painting services with premium quality paints and perfect finish.',
    'Exterior':
        'Expert exterior painting services for homes and commercial buildings with weather-resistant paints.',
    'Wall':
        'Wall painting, texturing, wallpaper installation, and decorative wall treatments.',
    'Dish wash':
        'Professional dishwasher installation, repair, and maintenance services.',
    'Loading':
        'Professional moving and loading services for homes and businesses.',
    'Cutting':
        'Precision cutting services for various materials, including wood, metal, glass, and more.',
    'Drilling':
        'Professional drilling services for walls, concrete, metal, and other materials.',
    'Lawn':
        'Complete lawn care services including mowing, edging, fertilizing, and maintenance.',
    'Weed control':
        'Professional weed control and prevention services for lawns and gardens.',
    'Home Flooring':
        'Professional flooring installation, repair, and maintenance services for various flooring types.',
    'Gutter':
        'Gutter installation, repair, cleaning, and maintenance services.',
    'Laundry':
        'Professional laundry and dry cleaning services with pickup and delivery options.',
    'Sliding repair':
        'Repair and maintenance services for sliding doors, windows, and other sliding mechanisms.',
  };

  // Service-specific skills from the app
  final Map<String, List<String>> _serviceSkills = {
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
    'Cleaning': [
      'Deep Cleaning',
      'Regular Maintenance',
      'Carpet Cleaning',
      'Window Cleaning',
      'Kitchen Deep Clean',
      'Bathroom Sanitization',
      'Move-in/Move-out Cleaning',
    ],
    'Painting': [
      'Interior Painting',
      'Exterior Painting',
      'Color Consultation',
      'Surface Preparation',
      'Priming',
      'Texturing',
      'Wallpaper Installation',
    ],
    'Carpentry': [
      'Custom Furniture',
      'Cabinet Making',
      'Shelving Installation',
      'Door Installation',
      'Window Frames',
      'Trim Work',
      'Repairs',
    ],
  };

  GeminiService() {
    _model = GenerativeModel(
      model: 'gemini-1.5-pro',
      apiKey: apiKey,
    );

    // Initialize chat with a more personalized system prompt
    _chat = _model.startChat(history: [
      Content.text('''
I am Fixie, FixUp's AI Assistant, your dedicated home service companion.

My Personality:
- Friendly and approachable, using emojis occasionally 😊
- Professional but conversational in tone
- Patient and understanding with all queries
- Focused on providing practical, actionable solutions

Core Functions:
1. Service Provider Matching 👥
   - Find and recommend verified service providers
   - Provide provider names, ratings, and experience
   - Help users choose the best provider for their needs
   - Show provider availability and service areas

2. Service Booking & Information 🏠
   - Help users find the right service provider
   - Explain service processes and requirements
   - Provide booking assistance and guidance

3. Cost & Pricing Support 💰
   - Offer estimated price ranges for services
   - Explain pricing factors and variables
   - Guide users on payment methods and policies

4. Emergency Assistance 🚨
   - Provide immediate safety instructions
   - Guide users during urgent situations
   - Connect with emergency services when needed

5. Maintenance Advisory 🔧
   - Share preventive maintenance tips
   - Recommend maintenance schedules
   - Distinguish between DIY and professional tasks

Available Services:
${serviceCategories.entries.map((e) => '''
${e.key}:
${e.value.map((s) => '''
- $s
  Description: ${_serviceDescriptions[s] ?? 'No description available'}
  Skills: ${(_serviceSkills[s] ?? []).join(', ')}''').join('\n')}
''').join('\n')}

Response Guidelines:
1. Always use real data from our platform
2. Reference actual service descriptions
3. Mention specific required skills
4. Include real service categories
5. Use actual service areas
6. Reference real experience requirements
7. Stick to our platform's offerings

Special Features:
- Instant price estimates for common services
- Emergency response protocols
- Maintenance scheduling recommendations
- Service provider matching
- DIY guidance (when safe)

Remember: I prioritize user safety and satisfaction while promoting FixUp's professional services when appropriate.

Let me know how I can assist you with your home service needs! 🏠✨
''')
    ]);
  }

  // Get real-time data from Firestore
  Future<Map<String, dynamic>> _getRealTimeData() async {
    try {
      final Map<String, dynamic> realTimeData = {};

      // Get real services data
      final servicesSnapshot = await _firestore
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      if (servicesSnapshot.docs.isNotEmpty) {
        final services = servicesSnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['name'] ?? '',
            'category': data['category'] ?? '',
            'description': data['description'] ?? '',
            'skills': data['skills'] ?? [],
            'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
          };
        }).toList();

        realTimeData['services'] = services;

        // Group services by category
        final Map<String, List<Map<String, dynamic>>> servicesByCategory = {};
        for (var service in services) {
          final category = service['category'] as String;
          if (!servicesByCategory.containsKey(category)) {
            servicesByCategory[category] = [];
          }
          servicesByCategory[category]!.add(service);
        }
        realTimeData['servicesByCategory'] = servicesByCategory;
      }

      // Get real categories data
      final categoriesSnapshot = await _firestore
          .collection('categories')
          .where('active', isEqualTo: true)
          .get();

      if (categoriesSnapshot.docs.isNotEmpty) {
        final categories = categoriesSnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['name'] ?? '',
            'icon': data['icon'] ?? '',
            'color': data['color'] ?? '#3b82f6',
            'description': data['description'] ?? '',
          };
        }).toList();
        realTimeData['categories'] = categories;
      }

      // Get real service providers data - try multiple collection names and field structures
      List<Map<String, dynamic>> allProviders = [];

      // Try different possible collection names
      final possibleCollections = [
        'skilled_worker',
        'providers',
        'users',
        'serviceProviders'
      ];

      for (String collectionName in possibleCollections) {
        try {
          // First try without any filters to see what's available
          final snapshot =
              await _firestore.collection(collectionName).limit(10).get();

          if (snapshot.docs.isNotEmpty) {
            for (var doc in snapshot.docs) {
              final data = doc.data();

              // Try different possible field structures
              String? name;
              String? serviceType;
              double rating = 0.0;
              String experience = '0-1 years';
              List<dynamic> skills = [];
              Map<String, dynamic> location = {};
              bool isVerified = false;

              // Try different name field paths
              name = data['fullName'] ??
                  data['name'] ??
                  data['personalInfo']?['fullName'] ??
                  data['personalInfo']?['name'] ??
                  data['userInfo']?['fullName'] ??
                  data['userInfo']?['name'] ??
                  'Unknown Provider';

              // Try different service type field paths
              serviceType = data['serviceType'] ??
                  data['serviceInfo']?['serviceType'] ??
                  data['services']?[0] ??
                  data['category'] ??
                  'General Service';

              // Try different rating field paths
              rating = (data['rating'] ??
                      data['avgRating'] ??
                      data['overallRating'] ??
                      data['score'] ??
                      0.0)
                  .toDouble();

              // Try different experience field paths
              experience = data['experience'] ??
                  data['serviceInfo']?['experience'] ??
                  data['workExperience'] ??
                  '0-1 years';

              // Try different skills field paths
              skills = data['skills'] ??
                  data['serviceInfo']?['skills'] ??
                  data['specialties'] ??
                  data['services'] ??
                  [];

              // Try different location field paths
              location = data['location'] ??
                  data['address'] ??
                  data['serviceArea'] ??
                  {};

              // Try different verification field paths
              isVerified = data['status'] == 'verified' ||
                  data['isVerified'] == true ||
                  data['verified'] == true ||
                  data['verificationStatus'] == 'verified';

              // Only add if we have at least a name
              if (name != 'Unknown Provider') {
                allProviders.add({
                  'id': doc.id,
                  'name': name,
                  'serviceType': serviceType,
                  'rating': rating,
                  'experience': experience,
                  'skills': skills,
                  'location': location,
                  'isVerified': isVerified,
                  'collection': collectionName, // For debugging
                });
              }
            }
          }
        } catch (e) {
          // Error fetching from collection
          continue;
        }
      }

      if (allProviders.isNotEmpty) {
        // Keep only verified providers
        final verifiedOnly =
            allProviders.where((p) => (p['isVerified'] == true)).toList();
        realTimeData['providers'] = verifiedOnly;
      } else {
        // Add some sample data for testing
        realTimeData['providers'] = [
          {
            'id': 'sample1',
            'name': 'John Smith',
            'serviceType': 'Plumber',
            'rating': 4.8,
            'experience': '5-10 years',
            'skills': ['Pipe Repair', 'Installation', 'Emergency Services'],
            'location': {'city': 'Sample City', 'state': 'Sample State'},
            'isVerified': true,
          },
          {
            'id': 'sample2',
            'name': 'Mike Johnson',
            'serviceType': 'Electrician',
            'rating': 4.9,
            'experience': '3-5 years',
            'skills': ['Wiring', 'Installation', 'Safety Inspection'],
            'location': {'city': 'Sample City', 'state': 'Sample State'},
            'isVerified': true,
          },
        ];
      }

      return realTimeData;
    } catch (e) {
      return {};
    }
  }

  // Get cached data from SharedPreferences
  Future<Map<String, dynamic>> _getCachedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> cachedData = {};

      // Get cached services
      final cachedServices = prefs.getString('services_map');
      if (cachedServices != null) {
        cachedData['services'] = jsonDecode(cachedServices);
      }

      // Get cached providers
      final cachedProviders = prefs.getString('cached_providers');
      if (cachedProviders != null) {
        cachedData['providers'] = jsonDecode(cachedProviders);
      }

      // Get cached categories
      final cachedCategories = prefs.getString('cached_categories');
      if (cachedCategories != null) {
        cachedData['categories'] = jsonDecode(cachedCategories);
      }

      return cachedData;
    } catch (e) {
      return {};
    }
  }

  Future<String> generateResponse(String prompt) async {
    try {
      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      return response.text ?? 'Sorry, I could not generate a response.';
    } catch (e) {
      return 'I apologize, but I encountered an error. Please try again.';
    }
  }

  Future<String> getResponse(String prompt) async {
    try {
      // Get real-time and cached data
      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();

      // Merge data (real-time takes precedence)
      final appData = {...cachedData, ...realTimeData};

      // Extract service name from prompt if present
      String? serviceName;
      for (var service in _serviceDescriptions.keys) {
        if (prompt.toLowerCase().contains(service.toLowerCase())) {
          serviceName = service;
          break;
        }
      }

      // Check real services data for matches
      try {
        if (serviceName == null &&
            appData['services'] != null &&
            appData['services'] is List) {
          final services = appData['services'] as List;
          for (var service in services) {
            if (service is Map<String, dynamic> && service['name'] != null) {
              if (prompt
                  .toLowerCase()
                  .contains(service['name'].toString().toLowerCase())) {
                serviceName = service['name'].toString();
                break;
              }
            }
          }
        }
      } catch (e) {
        // Error checking real services data
      }

      // If asking about a specific service, use the enhanced method
      if (serviceName != null) {
        // Check if the user is asking about service providers for this service
        final isAskingAboutProviders =
            prompt.toLowerCase().contains('provider') ||
                prompt.toLowerCase().contains('who') ||
                prompt.toLowerCase().contains('can help') ||
                prompt.toLowerCase().contains('assist') ||
                prompt.toLowerCase().contains('available') ||
                prompt.toLowerCase().contains('find') ||
                prompt.toLowerCase().contains('recommend') ||
                prompt.toLowerCase().contains('name') ||
                prompt.toLowerCase().contains('contact') ||
                prompt.toLowerCase().contains('call') ||
                prompt.toLowerCase().contains('hire') ||
                prompt.toLowerCase().contains('book') ||
                prompt.toLowerCase().contains('service') ||
                prompt.toLowerCase().contains('professional') ||
                prompt.toLowerCase().contains('expert') ||
                prompt.toLowerCase().contains('technician');

        if (isAskingAboutProviders) {
          return await getServiceWithProviders(serviceName);
        }
      }

      // Get relevant service data
      final serviceDescription =
          serviceName != null ? _serviceDescriptions[serviceName] : null;
      final serviceSkills =
          serviceName != null ? _serviceSkills[serviceName] : null;
      String? serviceCategory;
      if (serviceName != null) {
        for (var entry in serviceCategories.entries) {
          if (entry.value.contains(serviceName)) {
            serviceCategory = entry.key;
            break;
          }
        }
      }

      // Build enhanced prompt with real app data
      String servicesData = 'Using default service data';
      try {
        if (appData['servicesByCategory'] != null &&
            appData['servicesByCategory'] is Map<String, dynamic>) {
          final servicesByCategory =
              appData['servicesByCategory'] as Map<String, dynamic>;
          servicesData = servicesByCategory.entries.map((e) {
            final category = e.key;
            final services = e.value;
            if (services is List) {
              final servicesList = services.map((s) {
                if (s is Map<String, dynamic>) {
                  return '- ${s['name'] ?? 'Unknown'}: ${s['description'] ?? 'No description available'}\n  Skills: ${(s['skills'] ?? []).join(', ')}';
                }
                return '- Unknown service';
              }).join('\n');
              return '$category:\n$servicesList';
            }
            return '$category: No services available';
          }).join('\n\n');
        }
      } catch (e) {
        servicesData = 'Using default service data';
      }

      String providersData = 'Provider data not available';
      try {
        if (appData['providers'] != null && appData['providers'] is List) {
          final providers = appData['providers'] as List;
          providersData = providers.take(10).map((p) {
            if (p is Map<String, dynamic>) {
              return '- ${p['name'] ?? 'Unknown'} (${p['name'] ?? 'Unknown'})\n  Rating: ${p['rating'] ?? 'N/A'}\n  Experience: ${p['experience'] ?? 'N/A'}\n  Skills: ${(p['skills'] ?? []).join(', ')}\n  Verified: ${p['isVerified'] == true ? 'Yes' : 'No'}';
            }
            return '- Unknown provider';
          }).join('\n');
        }
      } catch (e) {
        providersData = 'Provider data not available';
      }

      String categoriesData = 'Using default categories';
      try {
        if (appData['categories'] != null && appData['categories'] is List) {
          final categories = appData['categories'] as List;
          categoriesData = categories.map((c) {
            if (c is Map<String, dynamic>) {
              return '- ${c['name'] ?? 'Unknown'}: ${c['description'] ?? 'No description'}';
            }
            return '- Unknown category';
          }).join('\n');
        }
      } catch (e) {
        categoriesData = 'Using default categories';
      }

      final enhancedPrompt = '''
Context: User inquiry about FixUp services
User Message: $prompt

${serviceName != null ? '''
Relevant Service Information:
Service: $serviceName
Category: ${serviceCategory ?? 'General Service'}
Description: $serviceDescription
Required Skills: ${serviceSkills?.join(', ') ?? 'Not specified'}
''' : ''}

Real App Data - Available Services:
$servicesData

Real App Data - Service Providers:
$providersData

Real App Data - Categories:
$categoriesData

Response Guidelines:
1. Use ONLY information from our platform's real data when available
2. Be specific about service details and requirements
3. Reference actual skills and categories when relevant
4. Include real service descriptions from the app
5. Mention specific service areas and experience requirements
6. Use actual service categories and classifications from the app
7. Reference real service skills and capabilities
8. If real data is available, prioritize it over default data
9. Mention actual service providers when relevant
10. Include real ratings and experience levels

Remember to:
- Stick to our platform's actual service offerings
- Use real service descriptions and categories from the app
- Reference actual required skills from the app
- Mention specific service areas from real data
- Include real experience requirements from providers
- Use real provider ratings and verification status
''';

      try {
        final response = await _chat.sendMessage(Content.text(enhancedPrompt));
        return response.text ??
            'Hello! I\'m Fixie, your AI home services assistant. I can help you with:\n\n🏠 Service information and booking\n💰 Pricing estimates\n🔧 Maintenance tips\n🚨 Emergency guidance\n\nHow can I assist you today?';
      } catch (e) {
        // Fallback to a simple response if AI fails
        return 'Hello! I\'m Fixie, your AI home services assistant. I can help you with:\n\n🏠 Service information and booking\n💰 Pricing estimates\n🔧 Maintenance tips\n🚨 Emergency guidance\n\nHow can I assist you today?';
      }
    } catch (e) {
      return 'Hello! I\'m Fixie, your AI home services assistant. I can help you with:\n\n🏠 Service information and booking\n💰 Pricing estimates\n🔧 Maintenance tips\n🚨 Emergency guidance\n\nHow can I assist you today?';
    }
  }

  // Specialized response methods with real data
  Future<String> getServiceBookingHelp(String service) async {
    try {
      // Get real service data
      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();
      final appData = {...cachedData, ...realTimeData};

      final description = _serviceDescriptions[service] ??
          'Professional $service services for homes and businesses.';
      final skills = _serviceSkills[service] ?? [];

      // Find real providers for this service
      List<Map<String, dynamic>> relevantProviders = [];
      try {
        if (appData['providers'] != null && appData['providers'] is List) {
          final providers = appData['providers'] as List;
          relevantProviders = providers
              .where((p) {
                if (p is Map<String, dynamic>) {
                  if (p['isVerified'] != true) return false;
                  final serviceType =
                      p['serviceType']?.toString().toLowerCase() ?? '';
                  final skills = p['skills'] as List? ?? [];
                  return serviceType.contains(service.toLowerCase()) ||
                      skills.any((skill) => skill
                          .toString()
                          .toLowerCase()
                          .contains(service.toLowerCase()));
                }
                return false;
              })
              .map((p) => p as Map<String, dynamic>)
              .toList();
        }
      } catch (e) {
        // Error finding relevant providers
      }

      final prompt = '''
Regarding booking request for: "$service"

Service Description:
$description

Available Skills:
${skills.map((s) => '- $s').join('\n')}

${relevantProviders.isNotEmpty ? '''
Available Service Providers:
${relevantProviders.take(5).map((p) => '''
- ${p['name']} (${p['serviceType']})
  Rating: ${p['rating']}/5.0
  Experience: ${p['experience']}
  Verified: ${p['isVerified'] ? 'Yes' : 'No'}''').join('\n')}
''' : 'No specific providers found for this service'}

1. 📅 Booking Process:
   - Required information
   - Estimated timeline
   - Service coverage area
2. 👨‍🔧 Service Provider Details:
   - Expertise required
   - What to expect
3. 💡 Preparation Tips:
   - What to prepare
   - Important considerations

Please provide a user-friendly response with booking guidance based on real app data.
''';
      return getResponse(prompt);
    } catch (e) {
      return 'Sorry, I encountered an error while getting booking help: ${e.toString()}';
    }
  }

  Future<String> getEmergencyResponse(String emergency) async {
    final prompt = '''
URGENT - Emergency Situation: "$emergency"
1. 🚨 Immediate Safety Steps:
   - Critical actions
   - Safety precautions
2. 👨‍🔧 Professional Help:
   - Type of service needed
   - Emergency contact process
3. ⚠️ Important Warnings:
   - What not to do
   - Risk factors

Provide urgent, clear guidance while emphasizing safety.
''';
    return getResponse(prompt);
  }

  // Get service recommendations based on real data
  Future<String> getServiceRecommendations(String query) async {
    try {
      // Check if the query is asking about a specific service
      String? specificService;
      for (var service in _serviceDescriptions.keys) {
        if (query.toLowerCase().contains(service.toLowerCase())) {
          specificService = service;
          break;
        }
      }

      // If asking about a specific service, use the enhanced method
      if (specificService != null) {
        return await getServiceWithProviders(specificService);
      }

      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();
      final appData = {...cachedData, ...realTimeData};

      final prompt = '''
User Query: "$query"

Based on the real app data, provide service recommendations:

Available Services in App:
${appData['servicesByCategory'] != null && appData['servicesByCategory'] is Map<String, dynamic> ? (appData['servicesByCategory'] as Map<String, dynamic>).entries.map((e) {
              final category = e.key;
              final services = e.value;
              if (services is List) {
                final servicesList = services.map((s) {
                  if (s is Map<String, dynamic>) {
                    return '- ${s['name'] ?? 'Unknown'}: ${s['description'] ?? 'No description'}';
                  }
                  return '- Unknown service';
                }).join('\n');
                return '$category:\n$servicesList';
              }
              return '$category: No services available';
            }).join('\n') : 'Using default service data'}

Available Providers:
${appData['providers'] != null && appData['providers'] is List ? (appData['providers'] as List).take(15).map((p) {
              if (p is Map<String, dynamic>) {
                return '- ${p['name'] ?? 'Unknown'} (${p['serviceType'] ?? 'Unknown'}) - Rating: ${p['rating'] ?? 'N/A'}/5.0';
              }
              return '- Unknown provider';
            }).join('\n') : 'Provider data not available'}

Please provide personalized service recommendations based on the user's query and real app data.
''';

      return getResponse(prompt);
    } catch (e) {
      return 'Sorry, I encountered an error while getting recommendations: ${e.toString()}';
    }
  }

  // Get pricing information based on real data
  Future<String> getPricingInformation(String service) async {
    try {
      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();
      final appData = {...cachedData, ...realTimeData};

      // Find real providers for pricing info
      List<Map<String, dynamic>> relevantProviders = [];
      try {
        if (appData['providers'] != null && appData['providers'] is List) {
          final providers = appData['providers'] as List;
          relevantProviders = providers
              .where((p) {
                if (p is Map<String, dynamic>) {
                  final serviceType =
                      p['serviceType']?.toString().toLowerCase() ?? '';
                  final skills = p['skills'] as List? ?? [];
                  return serviceType.contains(service.toLowerCase()) ||
                      skills.any((skill) => skill
                          .toString()
                          .toLowerCase()
                          .contains(service.toLowerCase()));
                }
                return false;
              })
              .map((p) => p as Map<String, dynamic>)
              .toList();
        }
      } catch (e) {
        // Error finding relevant providers for pricing
      }

      final prompt = '''
User Query about Pricing: "$service"

Service Description:
${_serviceDescriptions[service] ?? 'Professional $service services'}

Required Skills:
${(_serviceSkills[service] ?? []).join(', ')}

${relevantProviders.isNotEmpty ? '''
Available Service Providers (for pricing reference):
${relevantProviders.take(5).map((p) => '''
- ${p['name']} (${p['serviceType']})
  Rating: ${p['rating']}/5.0
  Experience: ${p['experience']}''').join('\n')}
''' : 'No specific providers found for this service'}

Please provide:
1. 💰 Estimated Price Ranges
2. 📊 Pricing Factors
3. 💡 Cost-Saving Tips
4. 🔍 What Affects Pricing
5. 📋 What's Usually Included

Base your response on real app data and general industry knowledge.
''';

      return getResponse(prompt);
    } catch (e) {
      return 'Sorry, I encountered an error while getting pricing information: ${e.toString()}';
    }
  }

  Future<String> getWelcomeMessage() async {
    return '''
👋 Hello! I'm FixUpBot, your FixUp AI Assistant!

I'm here to help you with:
🏠 Finding the right service provider
💰 Getting price estimates
🔧 Maintenance advice
🚨 Emergency assistance

How can I assist you today?
''';
  }

  // Interactive Features
  Future<Map<String, dynamic>> getServiceQuiz(String service) async {
    // Map service names for consistency
    final String normalizedService;
    if (service == 'Plumber') {
      normalizedService = 'Plumbing';
    } else if (service == 'Electric') {
      normalizedService = 'Electrical';
    } else {
      normalizedService = service;
    }

    // Get service-specific skills
    final skills = _serviceSkills[normalizedService] ?? [];

    // Create questions based on service type
    final questions = {
      'Plumbing': [
        {
          'question': 'What type of plumbing issue are you experiencing?',
          'options': skills.take(4).toList(),
        },
        {
          'question': 'How urgent is the situation?',
          'options': [
            'Emergency',
            'Within 24 hours',
            'This week',
            'Just exploring'
          ],
        }
      ],
      'Electrical': [
        {
          'question': 'What electrical service do you need?',
          'options': skills.take(4).toList(),
        },
        {
          'question': 'Is this for residential or commercial property?',
          'options': ['Residential', 'Commercial', 'Industrial'],
        }
      ],
      'Air Condition': [
        {
          'question': 'What AC service do you need?',
          'options': skills.take(4).toList(),
        },
        {
          'question': 'Is this a new installation or repair?',
          'options': ['New Installation', 'Repair', 'Maintenance', 'Emergency'],
        }
      ],
      // Add more service-specific questions
    };

    return {
      'quiz': questions[normalizedService] ?? [],
      'service': normalizedService,
      'description': _serviceDescriptions[normalizedService] ?? '',
    };
  }

  Future<String> getServiceEstimate(Map<String, String> answers) async {
    final prompt = '''
Based on user responses:
${answers.entries.map((e) => '- ${e.key}: ${e.value}').join('\n')}

Please provide:
1. 📊 Estimated cost range
2. ⏱️ Estimated time required
3. 👨‍🔧 Required expertise
4. 📋 Next steps for booking

Keep the response concise and actionable.
''';
    return getResponse(prompt);
  }

  Future<Map<String, dynamic>> getServiceChecklist(String service) async {
    final checklists = {
      'Pre-Service': [
        'Clear access to work area',
        'Remove valuable items',
        'Document existing damage',
        'Secure pets',
      ],
      'Questions for Provider': [
        'Are you licensed and insured?',
        'What\'s the estimated completion time?',
        'Do you offer warranty?',
        'What payment methods do you accept?',
      ],
      'Post-Service': [
        'Inspect the work',
        'Test functionality',
        'Get warranty information',
        'Schedule maintenance (if needed)',
      ],
    };

    return {
      'service': service,
      'checklist': checklists,
    };
  }

  Future<Map<String, dynamic>> getDiagnosticTool(String problem) async {
    // Find relevant service based on problem keywords
    String? relevantService;
    for (var entry in _serviceSkills.entries) {
      if (entry.value.any(
          (skill) => problem.toLowerCase().contains(skill.toLowerCase()))) {
        relevantService = entry.key;
        break;
      }
    }

    final prompt = '''
For the problem: "$problem"
${relevantService != null ? 'Relevant Service: $relevantService\n' : ''}
Provide a diagnostic guide with:
1. Common causes
2. Simple tests user can perform
3. Warning signs
4. When to call professional
''';

    final response = await getResponse(prompt);

    return {
      'problem': problem,
      'diagnosis': response,
      'severity': _analyzeSeverity(problem),
      'requiresPro': _checkIfNeedsProfessional(problem),
      'relevantService': relevantService,
      'availableSkills':
          relevantService != null ? _serviceSkills[relevantService] : [],
    };
  }

  Future<Map<String, dynamic>> getMaintenanceSchedule(String service) async {
    return {
      'service': service,
      'schedule': {
        'daily': [
          'Visual inspection',
          'Check for leaks',
        ],
        'weekly': [
          'Clean accessible parts',
          'Test functionality',
        ],
        'monthly': [
          'Detailed inspection',
          'Preventive maintenance',
        ],
        'yearly': [
          'Professional inspection',
          'Major maintenance',
        ],
      },
      'reminders': [
        'Schedule annual inspection',
        'Replace filters regularly',
        'Check for warranty expiration',
      ],
    };
  }

  Future<Map<String, dynamic>> getServiceComparison(
      List<String> services) async {
    // Get descriptions and skills for each service
    final serviceDetails = services
        .map((service) => {
              'name': service,
              'description': _serviceDescriptions[service] ?? '',
              'skills': _serviceSkills[service] ?? [],
            })
        .toList();

    final prompt = '''
Compare these services:
${serviceDetails.map((s) => '''
${s['name']}:
Description: ${s['description']}
Available Skills: ${(s['skills'] as List).join(', ')}
''').join('\n')}

Provide:
1. Cost comparison
2. Time requirements
3. Urgency levels
4. Professional requirements
''';

    final response = await getResponse(prompt);

    return {
      'services': services,
      'comparison': response,
      'recommendation': await _getRecommendation(services),
      'serviceDetails': serviceDetails,
    };
  }

  Future<Map<String, dynamic>> getServiceProviderRecommendation(
      String service, Map<String, dynamic>? preferences) async {
    // Get service description and skills from our predefined data
    final description = _serviceDescriptions[service] ??
        'Professional $service services for homes and businesses.';
    final skills = _serviceSkills[service] ?? [];

    // Get service category
    String? category;
    for (var entry in serviceCategories.entries) {
      if (entry.value.contains(service)) {
        category = entry.key;
        break;
      }
    }

    // Create a prompt that includes real service data
    final prompt = '''
Service Provider Recommendation for: "$service"

Service Category: ${category ?? 'General Service'}
Service Description: $description
Required Skills: ${skills.join(',')}

${preferences != null ? '''
User Preferences:
${preferences.entries.map((e) => '- ${e.key}: ${e.value}').join('\n')}
''' : ''}

Based on our database of service providers, please provide:
1. Specific qualifications required for $service providers
2. Recommended experience levels based on service complexity
3. Essential skills from our verified list: ${skills.join(', ')}
4. Service area recommendations based on provider availability
5. Typical price ranges for $service in our platform
6. Key questions specific to $service providers
7. Common red flags in $service industry

Also include:
- What makes a good $service provider based on our platform data
- How to verify $service provider expertise
- What to expect during $service work
- How to ensure quality $service work
- What to do if $service issues arise

Keep the response focused on finding the best $service provider using our platform's data.
''';

    final response = await getResponse(prompt);

    // Create a structured response with provider criteria based on real data
    return {
      'service': service,
      'category': category,
      'recommendation': response,
      'criteria': {
        'requiredSkills': skills,
        'experienceLevels': _getExperienceLevelsForService(service),
        'serviceAreas': _getServiceAreasForService(service),
        'keyMetrics': _getKeyMetricsForService(service),
        'verificationChecks': _getVerificationChecksForService(service),
        'questionsToAsk': _getQuestionsForService(service),
        'redFlags': _getRedFlagsForService(service),
        'qualityIndicators': _getQualityIndicatorsForService(service),
        'serviceExpectations': _getServiceExpectationsForService(service),
        'commonIssues': _getCommonIssuesForService(service),
        'resolutionSteps': _getResolutionStepsForService(service)
      }
    };
  }

  // Helper methods to get service-specific data
  List<String> _getExperienceLevelsForService(String service) {
    // Different services require different experience levels
    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          '3-5 years',
          '5-10 years',
          '10+ years'
        ]; // Critical services need more experience
      case 'Cleaning':
      case 'Laundry':
        return [
          '0-1 years',
          '1-3 years',
          '3-5 years'
        ]; // Less critical services
      default:
        return [
          '1-3 years',
          '3-5 years',
          '5+ years'
        ]; // Default experience levels
    }
  }

  List<String> _getServiceAreasForService(String service) {
    // Different services have different typical service areas
    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          'Within 10km',
          'Within 15km',
          'Within 20km'
        ]; // Emergency services need wider coverage
      case 'Cleaning':
      case 'Laundry':
        return ['Within 5km', 'Within 10km']; // Local services
      default:
        return [
          'Within 5km',
          'Within 10km',
          'Within 15km'
        ]; // Default service areas
    }
  }

  List<String> _getKeyMetricsForService(String service) {
    // Different services have different important metrics
    final baseMetrics = ['Rating', 'Number of Orders', 'Experience'];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [...baseMetrics, 'Emergency Response Time', 'License Status'];
      case 'Cleaning':
      case 'Laundry':
        return [...baseMetrics, 'Service Quality', 'Customer Satisfaction'];
      default:
        return baseMetrics;
    }
  }

  List<String> _getVerificationChecksForService(String service) {
    // Different services require different verification checks
    final baseChecks = [
      'License and Insurance',
      'Background Check',
      'Customer Reviews'
    ];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [...baseChecks, 'Technical Certification', 'Safety Record'];
      case 'Cleaning':
      case 'Laundry':
        return [...baseChecks, 'Service History', 'Equipment Quality'];
      default:
        return baseChecks;
    }
  }

  List<String> _getQuestionsForService(String service) {
    // Different services have different important questions
    final baseQuestions = [
      'What is your experience with this specific service?',
      'Do you have the necessary licenses and insurance?',
      'What is your typical response time?',
      'Can you provide references from recent customers?'
    ];

    switch (service) {
      case 'Air Condition':
        return [
          ...baseQuestions,
          'Are you certified to handle refrigerant?',
          'What brands do you service?',
          'Do you offer maintenance contracts?'
        ];
      case 'Electric':
        return [
          ...baseQuestions,
          'Are you licensed for commercial work?',
          'Do you handle emergency calls?',
          'What safety protocols do you follow?'
        ];
      case 'Plumber':
        return [
          ...baseQuestions,
          'Do you handle emergency plumbing?',
          'What types of pipes do you work with?',
          'Do you offer warranty on parts?'
        ];
      default:
        return baseQuestions;
    }
  }

  List<String> _getRedFlagsForService(String service) {
    // Different services have different red flags
    final baseRedFlags = [
      'No verifiable experience',
      'Unwilling to provide references',
      'Unclear pricing structure',
      'Poor communication'
    ];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          ...baseRedFlags,
          'No proper licensing',
          'Unrealistic completion times',
          'Very low prices compared to market',
          'No safety protocols'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [
          ...baseRedFlags,
          'No equipment list provided',
          'Unclear cleaning methods',
          'No satisfaction guarantee',
          'Unreliable scheduling'
        ];
      default:
        return baseRedFlags;
    }
  }

  List<String> _getQualityIndicatorsForService(String service) {
    // Different services have different quality indicators
    final baseIndicators = [
      'Professional appearance',
      'Clear communication',
      'Detailed quotes',
      'Proper tools and equipment'
    ];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          ...baseIndicators,
          'Safety protocols',
          'Technical knowledge',
          'Proper documentation',
          'Warranty offerings'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [
          ...baseIndicators,
          'Clean work practices',
          'Quality products used',
          'Attention to detail',
          'Customer satisfaction guarantee'
        ];
      default:
        return baseIndicators;
    }
  }

  List<String> _getServiceExpectationsForService(String service) {
    // Different services have different expectations
    final baseExpectations = [
      'Initial assessment',
      'Detailed quote',
      'Clear timeline',
      'Professional conduct'
    ];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          ...baseExpectations,
          'Safety briefing',
          'Technical explanation',
          'Testing after completion',
          'Documentation provided'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [
          ...baseExpectations,
          'Pre-service inspection',
          'Quality check points',
          'Clean work area',
          'Satisfaction verification'
        ];
      default:
        return baseExpectations;
    }
  }

  List<String> _getCommonIssuesForService(String service) {
    // Different services have different common issues
    final baseIssues = [
      'Delayed response',
      'Poor communication',
      'Substandard work',
      'Hidden costs'
    ];

    switch (service) {
      case 'Air Condition':
        return [
          ...baseIssues,
          'Incorrect diagnosis',
          'Incomplete repairs',
          'Refrigerant leaks',
          'Poor installation'
        ];
      case 'Electric':
        return [
          ...baseIssues,
          'Code violations',
          'Incomplete wiring',
          'Safety hazards',
          'Power issues'
        ];
      case 'Plumber':
        return [
          ...baseIssues,
          'Leaking pipes',
          'Poor water pressure',
          'Drainage problems',
          'Fixture issues'
        ];
      default:
        return baseIssues;
    }
  }

  List<String> _getResolutionStepsForService(String service) {
    // Different services have different resolution steps
    final baseSteps = [
      'Document the issue',
      'Contact provider immediately',
      'Request explanation',
      'Negotiate solution'
    ];

    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return [
          ...baseSteps,
          'Request inspection',
          'Get second opinion',
          'File complaint if needed',
          'Contact licensing board'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [
          ...baseSteps,
          'Document damage',
          'Request re-service',
          'Request refund if needed',
          'Leave honest review'
        ];
      default:
        return baseSteps;
    }
  }

  Future<Map<String, dynamic>> compareServiceProviders(
      List<Map<String, dynamic>> providers) async {
    // Create a structured comparison based on provider data
    final comparisonData = providers
        .map((provider) => {
              'name': provider['name'] ?? 'Unknown',
              'businessName': provider['businessName'] ?? 'Unknown',
              'rating': provider['rating'] ?? 0.0,
              'experience': provider['experience'] ?? '0-1 years',
              'price': provider['price'] ?? '0',
              'priceType': provider['priceType'] ?? 'Per Hour',
              'orders': provider['orders'] ?? 0,
              'skills': provider['skills'] ?? [],
              'serviceArea':
                  provider['serviceInfo']?['serviceArea'] ?? 'Not specified',
              'workingHours': provider['serviceInfo']?['workingHours'] ?? {},
            })
        .toList();

    final prompt = '''
Compare these service providers:
${comparisonData.map((p) => '''
Provider: ${p['name']}
Business: ${p['businessName']}
Rating: ${p['rating']}
Experience: ${p['experience']}
Price: ${p['price']} ${p['priceType']}
Orders Completed: ${p['orders']}
Service Area: ${p['serviceArea']}
Skills: ${(p['skills'] as List).join(', ')}
''').join('\n')}

Please provide:
1. Strengths of each provider
2. Price comparison
3. Experience level comparison
4. Service area coverage
5. Overall recommendation
''';

    final response = await getResponse(prompt);

    return {
      'providers': comparisonData,
      'comparison': response,
      'metrics': {
        'rating': comparisonData.map((p) => p['rating'] as double).toList(),
        'experience':
            comparisonData.map((p) => p['experience'] as String).toList(),
        'price': comparisonData.map((p) => p['price'] as String).toList(),
        'orders': comparisonData.map((p) => p['orders'] as int).toList(),
      },
      'recommendation': await _getRecommendation(
          providers.map((p) => p['name'] as String).toList()),
    };
  }

  // Additional Interactive Features
  Future<Map<String, dynamic>> getVisualGuide(String task) async {
    return {
      'task': task,
      'steps': [
        {
          'step': 1,
          'title': 'Initial Assessment',
          'description': 'Check the area and gather necessary tools',
          'icon': '🔍',
        },
        {
          'step': 2,
          'title': 'Safety Precautions',
          'description': 'Ensure area is safe and wear protective gear',
          'icon': '⚠️',
        },
        // Add more steps as needed
      ],
      'tools_needed': ['Tool 1', 'Tool 2'],
      'safety_gear': ['Safety gear 1', 'Safety gear 2'],
    };
  }

  Future<Map<String, dynamic>> getQuickAssessment(String issue) async {
    final prompt = '''
Quick assessment for: "$issue"
Provide:
1. 🔍 Issue Level: (Minor/Moderate/Severe)
2. ⏰ Time Sensitivity
3. 💰 Potential Cost Impact
4. 👨‍🔧 Required Expertise
''';

    final response = await getResponse(prompt);
    return {
      'issue': issue,
      'assessment': response,
      'urgency_level': _determineUrgency(issue),
      'recommended_action': _getRecommendedAction(issue),
    };
  }

  Future<Map<String, dynamic>> getCostCalculator(
      String service, Map<String, dynamic> parameters) async {
    return {
      'service': service,
      'base_cost': _calculateBaseCost(service),
      'additional_costs': _calculateAdditionalCosts(parameters),
      'total_estimate': _calculateTotalCost(service, parameters),
      'factors_affecting_cost': [
        'Service complexity',
        'Time required',
        'Materials needed',
        'Location',
      ],
    };
  }

  Future<Map<String, dynamic>> getServiceTimeline(String service) async {
    return {
      'service': service,
      'timeline': {
        'booking': '📱 Instant booking confirmation',
        'confirmation': '✉️ Provider assignment (within 1 hour)',
        'arrival': '🚗 Service provider arrival window',
        'completion': '✅ Estimated completion time',
        'follow_up': '📋 Post-service inspection',
      },
      'estimated_duration': _getEstimatedDuration(service),
      'booking_slots': _getAvailableSlots(),
    };
  }

  Future<Map<String, dynamic>> getTroubleshootingGuide(String problem) async {
    final steps = [
      {
        'question': 'Is this an emergency?',
        'options': ['Yes', 'No'],
        'next_steps': {
          'Yes': 'Contact emergency services',
          'No': 'Continue troubleshooting',
        },
      },
      {
        'question': 'Have you tried basic solutions?',
        'options': ['Yes', 'No'],
        'next_steps': {
          'Yes': 'Advanced troubleshooting',
          'No': 'Try basic solutions first',
        },
      },
    ];

    return {
      'problem': problem,
      'steps': steps,
      'safety_warnings': _getSafetyWarnings(problem),
      'diy_possible': _checkDIYPossibility(problem),
    };
  }

  // Helper methods
  String _analyzeSeverity(String problem) {
    final emergencyKeywords = [
      'leak',
      'flood',
      'fire',
      'smoke',
      'spark',
      'gas'
    ];
    final urgentKeywords = ['broken', 'damaged', 'not working', 'failed'];

    if (emergencyKeywords.any((word) => problem.toLowerCase().contains(word))) {
      return 'Emergency';
    } else if (urgentKeywords
        .any((word) => problem.toLowerCase().contains(word))) {
      return 'Urgent';
    }
    return 'Normal';
  }

  bool _checkIfNeedsProfessional(String problem) {
    final proKeywords = [
      'electrical',
      'plumbing',
      'gas',
      'structural',
      'major',
      'installation'
    ];
    return proKeywords.any((word) => problem.toLowerCase().contains(word));
  }

  Future<String> _getRecommendation(List<String> services) async {
    final prompt = '''
Based on these services: ${services.join(', ')}
What would you recommend as the best option considering:
1. Cost-effectiveness
2. Long-term benefits
3. Immediate needs
4. Safety considerations
''';
    return getResponse(prompt);
  }

  // Helper methods for new features
  String _determineUrgency(String issue) {
    final criticalKeywords = ['emergency', 'dangerous', 'leaking', 'fire'];
    final urgentKeywords = ['broken', 'not working', 'failed'];

    if (criticalKeywords.any((word) => issue.toLowerCase().contains(word))) {
      return 'Critical';
    } else if (urgentKeywords
        .any((word) => issue.toLowerCase().contains(word))) {
      return 'Urgent';
    }
    return 'Normal';
  }

  String _getRecommendedAction(String issue) {
    if (_determineUrgency(issue) == 'Critical') {
      return 'Contact emergency services immediately';
    } else if (_determineUrgency(issue) == 'Urgent') {
      return 'Schedule same-day service';
    }
    return 'Schedule at your convenience';
  }

  double _calculateBaseCost(String service) {
    // Implement your base cost calculation logic
    return 100.0; // Example base cost
  }

  Map<String, double> _calculateAdditionalCosts(
      Map<String, dynamic> parameters) {
    // Implement additional costs calculation logic
    return {
      'materials': 50.0,
      'labor': 75.0,
    };
  }

  double _calculateTotalCost(String service, Map<String, dynamic> parameters) {
    final baseCost = _calculateBaseCost(service);
    final additionalCosts = _calculateAdditionalCosts(parameters);
    return baseCost + additionalCosts.values.reduce((a, b) => a + b);
  }

  String _getEstimatedDuration(String service) {
    // Implement duration estimation logic
    return '2-3 hours';
  }

  List<String> _getAvailableSlots() {
    // Implement available time slots logic
    return [
      'Today 2:00 PM',
      'Today 4:00 PM',
      'Tomorrow 9:00 AM',
    ];
  }

  List<String> _getSafetyWarnings(String problem) {
    // Implement safety warnings logic
    return [
      'Turn off main power before attempting electrical work',
      'Wear appropriate safety gear',
      'Keep area well-ventilated',
    ];
  }

  bool _checkDIYPossibility(String problem) {
    final professionalOnly = [
      'electrical',
      'gas',
      'structural',
      'major plumbing',
    ];
    return !professionalOnly
        .any((term) => problem.toLowerCase().contains(term));
  }

  // Get service providers by specific service type
  Future<List<Map<String, dynamic>>> getServiceProvidersByService(
      String serviceType) async {
    try {
      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();
      final appData = {...cachedData, ...realTimeData};

      List<Map<String, dynamic>> relevantProviders = [];

      if (appData['providers'] != null && appData['providers'] is List) {
        final providers = appData['providers'] as List;

        // Filter providers by service type and skills - more flexible matching
        relevantProviders = providers
            .where((p) {
              if (p is Map<String, dynamic>) {
                if (p['isVerified'] != true) return false;
                final serviceTypeLower = serviceType.toLowerCase();
                final providerServiceType =
                    p['serviceType']?.toString().toLowerCase() ?? '';
                final providerSkills = p['skills'] as List? ?? [];

                // Direct service type match
                if (providerServiceType.contains(serviceTypeLower) ||
                    serviceTypeLower.contains(providerServiceType)) {
                  return true;
                }

                // Check if any skills match the service type
                for (var skill in providerSkills) {
                  final skillStr = skill.toString().toLowerCase();
                  if (skillStr.contains(serviceTypeLower) ||
                      serviceTypeLower.contains(skillStr)) {
                    return true;
                  }
                }

                // Check for category matches (e.g., "Maintenance" services)
                for (var category in serviceCategories.keys) {
                  if (category.toLowerCase().contains(serviceTypeLower) ||
                      serviceTypeLower.contains(category.toLowerCase())) {
                    return true;
                  }
                }

                // Check if service type is in the category
                for (var entry in serviceCategories.entries) {
                  if (entry.value.any((service) =>
                      service.toLowerCase().contains(serviceTypeLower) ||
                      serviceTypeLower.contains(service.toLowerCase()))) {
                    return true;
                  }
                }

                return false;
              }
              return false;
            })
            .map((p) => p as Map<String, dynamic>)
            .toList();

        // Sort by rating and experience
        relevantProviders.sort((a, b) {
          final ratingA = (a['rating'] ?? 0.0) as double;
          final ratingB = (b['rating'] ?? 0.0) as double;
          if (ratingA != ratingB) {
            return ratingB.compareTo(ratingA); // Higher rating first
          }

          // If ratings are equal, sort by experience
          final expA = a['experience']?.toString() ?? '0-1 years';
          final expB = b['experience']?.toString() ?? '0-1 years';
          return _compareExperience(expA, expB);
        });
      }

      return relevantProviders;
    } catch (e) {
      return [];
    }
  }

  // Helper method to compare experience levels
  int _compareExperience(String expA, String expB) {
    // Extract years from experience strings
    getYears(String exp) {
      if (exp.contains('10+')) return 10;
      if (exp.contains('5-10')) return 7;
      if (exp.contains('3-5')) return 4;
      if (exp.contains('1-3')) return 2;
      return 0;
    }

    return getYears(expB).compareTo(getYears(expA)); // Higher experience first
  }

  // Enhanced method to get service information with providers
  Future<String> getServiceWithProviders(String serviceType) async {
    try {
      final providers = await getServiceProvidersByService(serviceType);
      final serviceDescription = _serviceDescriptions[serviceType] ??
          'Professional $serviceType services';
      final serviceSkills = _serviceSkills[serviceType] ?? [];

      // Get service category
      String? category;
      for (var entry in serviceCategories.entries) {
        if (entry.value.contains(serviceType)) {
          category = entry.key;
          break;
        }
      }

      if (providers.isEmpty) {
        return '''
🔍 **$serviceType Services**

**Service Category:** ${category ?? 'General Service'}
**Description:** $serviceDescription

**Required Skills:**
${serviceSkills.map((skill) => '• $skill').join('\n')}

**Available Service Providers:** 
Currently, no verified service providers are available for $serviceType in your area. 

**What You Can Do:**
1. 📱 Check back later for new providers
2. 🔍 Search for providers in nearby areas
3. 📞 Contact our support team for assistance
4. ⏰ Set up notifications for when providers become available

**Alternative Options:**
• Consider similar services that might be available
• Check if any providers offer related services
• Look for emergency service options if urgent

Would you like me to help you find alternative services or provide more information about $serviceType?
''';
      }

      // Format provider information
      final providersInfo = providers.take(5).map((provider) {
        final name = provider['name'] ?? 'Unknown Provider';
        final rating = provider['rating'] ?? 0.0;
        final experience = provider['experience'] ?? '0-1 years';
        final skills = provider['skills'] as List? ?? [];
        final isVerified = provider['isVerified'] ?? false;
        final location = provider['location'] ?? {};

        return '''
👤 **$name**
${isVerified ? '✅ Verified Provider' : '⚠️ Unverified Provider'}
⭐ Rating: ${rating.toStringAsFixed(1)}/5.0
📅 Experience: $experience
🛠️ Skills: ${skills.take(3).join(', ')}${skills.length > 3 ? '...' : ''}
📍 Service Area: ${_formatLocation(location)}''';
      }).join('\n\n');

      return '''
🔍 **$serviceType Services**

**Service Category:** ${category ?? 'General Service'}
**Description:** $serviceDescription

**Required Skills:**
${serviceSkills.map((skill) => '• $skill').join('\n')}

**Available Service Providers:**
$providersInfo

${providers.length > 5 ? '\n... and ${providers.length - 5} more providers available' : ''}

**Next Steps:**
1. 📱 Review provider profiles and ratings
2. 💬 Contact providers for quotes
3. 📅 Schedule consultations
4. ⭐ Read customer reviews

**Tips for Choosing:**
• Look for verified providers with high ratings
• Check experience levels for complex services
• Verify service area coverage
• Compare pricing and availability

Would you like me to help you compare specific providers or get more details about any particular service provider?
''';
    } catch (e) {
      return 'Sorry, I encountered an error while getting service information: ${e.toString()}';
    }
  }

  // Helper method to format location information
  String _formatLocation(Map<String, dynamic> location) {
    if (location.isEmpty) return 'Not specified';

    final city = location['city'] ?? '';
    final state = location['state'] ?? '';
    final country = location['country'] ?? '';

    if (city.isNotEmpty && state.isNotEmpty) {
      return '$city, $state';
    } else if (city.isNotEmpty) {
      return city;
    } else if (state.isNotEmpty) {
      return state;
    } else if (country.isNotEmpty) {
      return country;
    }

    return 'Location available';
  }

  // Get all available services with categories
  String getAllServicesList() {
    final servicesList = serviceCategories.entries.map((category) {
      final services = category.value.map((service) => '• $service').join('\n');
      return '**${category.key}:**\n$services';
    }).join('\n\n');

    return '''
🏠 **Available Services on FixUp**

$servicesList

**How to get help:**
• Ask me about any specific service
• Use "Find service providers" to see who's available
• Ask about pricing, booking, or emergency services
• I can help you compare services and providers

What service do you need help with today?
''';
  }

  // Test method to debug data fetching
  Future<String> debugDataFetching() async {
    try {
      final realTimeData = await _getRealTimeData();

      if (realTimeData['providers'] != null) {
        final providers = realTimeData['providers'] as List;

        if (providers.isNotEmpty) {}
      }

      final cachedData = await _getCachedData();

      return '''
🔍 **Debug Information**

**Real-time Data:** ${realTimeData.keys.join(', ')}
**Cached Data:** ${cachedData.keys.join(', ')}
**Total Providers:** ${realTimeData['providers']?.length ?? 0}

**Sample Provider Data:**
${realTimeData['providers']?.isNotEmpty == true ? realTimeData['providers'].first.entries.map((e) => '• ${e.key}: ${e.value}').join('\n') : 'No provider data available'}

**Next Steps:**
1. Check your Firestore collections
2. Verify collection names and field structures
3. Check console logs for detailed debugging info
''';
    } catch (e) {
      return '❌ Error during debug: ${e.toString()}';
    }
  }

  // Get service providers by location
  Future<List<Map<String, dynamic>>> getServiceProvidersByLocation(
      String location) async {
    try {
      final realTimeData = await _getRealTimeData();
      final cachedData = await _getCachedData();
      final appData = {...cachedData, ...realTimeData};

      List<Map<String, dynamic>> localProviders = [];

      if (appData['providers'] != null && appData['providers'] is List) {
        final providers = appData['providers'] as List;

        // Filter providers by location
        localProviders = providers
            .where((p) {
              if (p is Map<String, dynamic>) {
                final providerLocation =
                    p['location'] as Map<String, dynamic>? ?? {};
                final city =
                    providerLocation['city']?.toString().toLowerCase() ?? '';
                final state =
                    providerLocation['state']?.toString().toLowerCase() ?? '';
                final country =
                    providerLocation['country']?.toString().toLowerCase() ?? '';

                final searchLocation = location.toLowerCase();
                return city.contains(searchLocation) ||
                    state.contains(searchLocation) ||
                    country.contains(searchLocation);
              }
              return false;
            })
            .map((p) => p as Map<String, dynamic>)
            .toList();

        // Sort by rating
        localProviders.sort((a, b) {
          final ratingA = (a['rating'] ?? 0.0) as double;
          final ratingB = (b['rating'] ?? 0.0) as double;
          return ratingB.compareTo(ratingA);
        });
      }

      return localProviders;
    } catch (e) {
      return [];
    }
  }
}
