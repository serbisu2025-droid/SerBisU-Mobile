import 'dart:math' show pi, sin;
import 'package:flutter/material.dart';
import '../../services/gemini_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<ChatMessage> _messages = [];
  final GeminiService _gemini = GeminiService();
  bool _isTyping = false;

  // Conversation context tracking
  String? _lastAIResponse;
  bool _waitingForFollowUp = false;

  // Location helper methods
  Future<Position?> _getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      return position;
    } catch (e) {
      debugPrint('Error getting current position: $e');
      return null;
    }
  }

  double _distanceKm(
      double fromLat, double fromLng, double toLat, double toLng) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng) / 1000.0;
  }

  /// Get homeowner's current location from GPS or stored profile data
  Future<Map<String, double>?> _getHomeownerLocation() async {
    try {
      // First try to get current GPS location
      final currentPos = await _getCurrentPosition();
      if (currentPos != null) {
        return {
          'lat': currentPos.latitude,
          'lng': currentPos.longitude,
        };
      }

      // Fallback to stored homeowner location
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (doc.exists) {
          final data = doc.data()!;
          return _extractHomeownerCoordinates(data);
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error getting homeowner location: $e');
      return null;
    }
  }

  /// Extract coordinates from homeowner data
  Map<String, double>? _extractHomeownerCoordinates(Map<String, dynamic> data) {
    try {
      // Try coordinates field first (GeoPoint)
      final coords = data['coordinates'];
      if (coords is GeoPoint) {
        return {
          'lat': coords.latitude,
          'lng': coords.longitude,
        };
      }

      // Try location field
      final loc = data['location'];
      if (loc is Map) {
        final lat = loc['latitude'] ?? loc['lat'];
        final lng = loc['longitude'] ?? loc['lng'] ?? loc['long'];

        if (lat is num && lng is num) {
          return {
            'lat': lat.toDouble(),
            'lng': lng.toDouble(),
          };
        } else if (lat is String && lng is String) {
          final latDouble = double.tryParse(lat);
          final lngDouble = double.tryParse(lng);
          if (latDouble != null && lngDouble != null) {
            return {
              'lat': latDouble,
              'lng': lngDouble,
            };
          }
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error extracting homeowner coordinates: $e');
      return null;
    }
  }

  /// Extract coordinates from service provider data
  Map<String, double>? _extractProviderCoordinates(Map<String, dynamic> data) {
    try {
      // 1) Try coordinates field (GeoPoint)
      final coords = data['coordinates'];
      if (coords is GeoPoint) {
        return {
          'lat': coords.latitude,
          'lng': coords.longitude,
        };
      }

      // 2) Try location field (most common for service providers)
      final loc = data['location'];
      if (loc is Map) {
        // Check for lat/lng format (service provider format)
        final lat = loc['lat'];
        final lng = loc['lng'];

        if (lat is num && lng is num) {
          return {
            'lat': lat.toDouble(),
            'lng': lng.toDouble(),
          };
        }

        // Check for latitude/longitude format
        final latitude = loc['latitude'];
        final longitude = loc['longitude'] ?? loc['long'];

        if (latitude is num && longitude is num) {
          return {
            'lat': latitude.toDouble(),
            'lng': longitude.toDouble(),
          };
        }

        // Check for nested coordinates
        final nestedCoords = loc['coordinates'];
        if (nestedCoords is GeoPoint) {
          return {
            'lat': nestedCoords.latitude,
            'lng': nestedCoords.longitude,
          };
        }
      }

      // 3) Try serviceInfo.coordinates
      final serviceInfo = data['serviceInfo'];
      if (serviceInfo is Map) {
        final siCoords = serviceInfo['coordinates'];
        if (siCoords is GeoPoint) {
          return {
            'lat': siCoords.latitude,
            'lng': siCoords.longitude,
          };
        }

        final siLoc = serviceInfo['location'];
        if (siLoc is Map) {
          final lat = siLoc['lat'] ?? siLoc['latitude'];
          final lng = siLoc['lng'] ?? siLoc['longitude'] ?? siLoc['long'];

          if (lat is num && lng is num) {
            return {
              'lat': lat.toDouble(),
              'lng': lng.toDouble(),
            };
          }
        }
      }

      // 4) Try businessInfo.coordinates
      final businessInfo = data['businessInfo'];
      if (businessInfo is Map) {
        final biCoords = businessInfo['coordinates'];
        if (biCoords is GeoPoint) {
          return {
            'lat': biCoords.latitude,
            'lng': biCoords.longitude,
          };
        }

        final biLoc = businessInfo['location'];
        if (biLoc is Map) {
          final lat = biLoc['lat'] ?? biLoc['latitude'];
          final lng = biLoc['lng'] ?? biLoc['longitude'] ?? biLoc['long'];

          if (lat is num && lng is num) {
            return {
              'lat': lat.toDouble(),
              'lng': lng.toDouble(),
            };
          }
        }
      }

      // 5) Try serviceArea.center
      final serviceArea = data['serviceArea'];
      if (serviceArea is Map) {
        final center = serviceArea['center'];
        if (center is GeoPoint) {
          return {
            'lat': center.latitude,
            'lng': center.longitude,
          };
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error extracting provider coordinates: $e');
      return null;
    }
  }

  /// Handle follow-up responses based on previous AI question
  String _handleFollowUpResponse(String userResponse, String lastAIResponse) {
    debugPrint('Handling follow-up: "$userResponse" to "$lastAIResponse"');

    // If user is asking about a specific service mentioned in previous response
    if (lastAIResponse.contains('What home service') &&
        (userResponse.contains('plumbing') ||
            userResponse.contains('electrical') ||
            userResponse.contains('cleaning') ||
            userResponse.contains('painting'))) {
      return '''Great choice! ${userResponse.toUpperCase()} is a popular service in SerBisU. 

**To find $userResponse providers:**
1. **Search**: Type "$userResponse" in the search bar
2. **Browse Categories**: Check the relevant category
3. **View Providers**: See all available $userResponse professionals
4. **Check Ratings**: Look for highly-rated providers
5. **Contact**: Message providers to discuss your needs

**What specific $userResponse work do you need done?**''';
    }

    // If user is asking about booking process
    if (lastAIResponse.contains('How can I help') &&
        (userResponse.contains('book') || userResponse.contains('schedule'))) {
      return '''Perfect! Here's how to book services in SerBisU:

**Step-by-Step Booking:**
1. **Find Provider**: Search or browse for your service
2. **View Profile**: Check ratings, experience, and availability
3. **Message Provider**: Discuss your specific needs
4. **Get Quote**: Ask for pricing and timeline
5. **Schedule**: Set up appointment time
6. **Confirm**: Finalize your booking

**What type of service do you want to book?**''';
    }

    // If user is asking about support
    if (lastAIResponse.contains('What specific problem') &&
        (userResponse.contains('scam') ||
            userResponse.contains('fraud') ||
            userResponse.contains('fake'))) {
      return '''**🚨 Scam Alert - Immediate Action Required!**

**Report This Scam:**
1. **Go to Settings** → Customer Support
2. **Select "Report Scam"** → Choose urgent priority
3. **Provide Details** → Include screenshots and evidence
4. **Submit Report** → Our team will investigate immediately

**Safety Steps:**
• Stop all communication with the scammer
• Don't send any money or personal information
• Block the fraudulent account
• Report to SerBisU support immediately

**Need immediate help?** Contact support through Settings → Customer Support → Live Chat

**What evidence do you have of this scam?**''';
    }

    // If user is asking about app features
    if (lastAIResponse.contains('What home service can I help you find') &&
        (userResponse.contains('how') ||
            userResponse.contains('what') ||
            userResponse.contains('where'))) {
      return '''I'd be happy to explain SerBisU features! 

**Key Features:**
• **Search & Browse** - Find services by category or keyword
• **Provider Profiles** - View ratings, experience, and reviews
• **Real-time Messaging** - Chat directly with providers
• **Location Services** - Find providers near you
• **Booking System** - Schedule appointments easily
• **Rating System** - Rate and review services

**Which feature would you like to learn more about?**''';
    }

    // Default follow-up response
    return '''Thanks for your response! 😊

Based on what you've told me, I can help you with that through SerBisU. Let me know:

• **What specific service do you need?**
• **When do you need it done?**
• **What's your location?**

Or if you have any other questions about SerBisU, just ask!''';
  }

  /// Get scam and support response
  String _getScamSupportResponse(String query) {
    if (query.contains('scam') ||
        query.contains('fraud') ||
        query.contains('fake')) {
      return '''**🚨 Scam Reporting & Safety in SerBisU**

**How to Report Scams:**
1. **Go to Settings** → Tap the profile icon in the app
2. **Find "Customer Support"** → Look for the support/help section
3. **Select "Report Issue"** → Choose the appropriate category
4. **Fill Report Form** → Provide details about the scam
5. **Submit Report** → Our team will investigate immediately

**What to Report:**
• Fake service providers
• Fraudulent requests for money
• Suspicious behavior
• Unauthorized charges
• Phishing attempts

**Safety Tips:**
• Only communicate through SerBisU's messaging system
• Never share personal financial information
• Verify provider credentials before booking
• Report suspicious activity immediately
• Use SerBisU's secure payment system

**Emergency Contact:**
• Use the "Report Scam" button in settings
• Contact customer support through the app
• Include screenshots and details

**Remember:** SerBisU will never ask for your password or payment details outside the app!''';
    } else if (query.contains('customer support') ||
        query.contains('help') ||
        query.contains('contact')) {
      return '''**📞 Customer Support in SerBisU**

**How to Contact Support:**
1. **Open SerBisU App** → Go to your profile
2. **Tap "Settings"** → Find the settings menu
3. **Select "Customer Support"** → Look for help/support option
4. **Choose Contact Method:**
   • **Live Chat** - Instant support
   • **Email Support** - Detailed assistance
   • **Phone Support** - Direct conversation

**What Support Can Help With:**
• Account issues
• Booking problems
• Payment concerns
• App technical issues
• Provider disputes
• General questions

**Response Times:**
• **Live Chat**: Immediate
• **Email**: Within 24 hours
• **Phone**: Business hours

**Pro Tip:** Use the in-app support for fastest response!''';
    } else if (query.contains('problem') ||
        query.contains('issue') ||
        query.contains('complaint')) {
      return '''**🔧 Problem Resolution in SerBisU**

**For Service Issues:**
1. **Contact Provider First** → Use SerBisU messaging
2. **Rate & Review** → Leave honest feedback
3. **Report to Support** → If issue persists

**For App Problems:**
1. **Check Settings** → Ensure app is updated
2. **Restart App** → Close and reopen SerBisU
3. **Contact Support** → Through settings menu

**For Payment Issues:**
1. **Check Payment Method** → Verify card/bank details
2. **Review Transaction** → Check booking history
3. **Contact Support** → For refunds or disputes

**Quick Fixes:**
• **Can't find providers?** → Check location permissions
• **Messages not sending?** → Check internet connection
• **Booking failed?** → Try again or contact support

**Need immediate help?** Go to Settings → Customer Support → Live Chat''';
    }

    return '''**🆘 Need Help with SerBisU?**

**Quick Support Options:**
• **Settings** → Customer Support → Live Chat
• **Settings** → Customer Support → Email
• **Settings** → Report Issue → Choose category

**Common Issues:**
• Can't find service providers
• Booking problems
• Payment issues
• App not working
• Provider disputes

**Emergency:** Use the "Report Scam" option in settings for urgent issues.

What specific problem are you experiencing?''';
  }

  /// Get human-like response for general conversation
  String _getHumanLikeResponse(String query) {
    if (query.contains('hi') ||
        query.contains('hello') ||
        query.contains('hey')) {
      final greetings = [
        "Hi there! 👋 How can I help you with SerBisU today?",
        "Hello! 😊 I'm here to help you find the best home services. What do you need?",
        "Hey! 👋 Ready to help you with your home service needs!",
        "Hi! 😊 What home service can I help you find today?"
      ];
      return greetings[DateTime.now().millisecond % greetings.length];
    } else if (query.contains('good morning')) {
      return "Good morning! ☀️ I hope you have a great day! How can I help you with SerBisU today?";
    } else if (query.contains('good afternoon')) {
      return "Good afternoon! 🌤️ How can I assist you with your home service needs?";
    } else if (query.contains('good evening')) {
      return "Good evening! 🌙 What home service can I help you find?";
    } else if (query.contains('how are you') || query.contains('what\'s up')) {
      return "I'm doing great, thanks for asking! 😊 I'm here and ready to help you with SerBisU. What home service do you need?";
    } else if (query.contains('thanks') || query.contains('thank you')) {
      return "You're very welcome! 😊 Is there anything else I can help you with regarding SerBisU?";
    } else if (query.contains('bye') || query.contains('goodbye')) {
      return "Goodbye! 👋 Have a great day and don't hesitate to come back if you need help with SerBisU!";
    }

    return "Hi! 😊 I'm here to help you with SerBisU home services. What can I do for you today?";
  }

  /// Get polite decline response for non-service requests
  String _getPoliteDeclineResponse(String query) {
    if (query.contains('money') ||
        query.contains('give me') ||
        query.contains('loan') ||
        query.contains('cash')) {
      return "I'm sorry, but I can't help with money or financial requests. 😅 I'm here to help you find home service providers through SerBisU. Is there a home service you need help with?";
    } else if (query.contains('job') ||
        query.contains('work') ||
        query.contains('hire')) {
      return "I can't help with job requests, but I can help you find service providers for your home needs! 🏠 What home service are you looking for?";
    } else if (query.contains('dating') || query.contains('relationship')) {
      return "I'm focused on helping with home services through SerBisU! 😊 Is there a home service provider you need help finding?";
    } else if (query.contains('weather')) {
      return "I can't check the weather, but I can help you find home service providers! 🏠 What service do you need?";
    } else if (query.contains('news') ||
        query.contains('sports') ||
        query.contains('entertainment')) {
      return "I'm here to help with SerBisU home services! 😊 What home service can I help you find today?";
    } else if (query.contains('shopping') ||
        query.contains('buy') ||
        query.contains('sell')) {
      return "I can't help with shopping, but I can help you find service providers for your home! 🏠 What home service do you need?";
    } else if (query.contains('travel') ||
        query.contains('food') ||
        query.contains('restaurant')) {
      return "I'm focused on home services through SerBisU! 🏠 Is there a home service provider you need help finding?";
    }

    return "I'm sorry, but I can only help with SerBisU home services. 😊 What home service can I help you find today?";
  }

  /// Get specific app feature response
  String _getAppFeatureResponse(String query, Map<String, dynamic> appData) {
    if (query.contains('how to') || query.contains('how do i')) {
      if (query.contains('book') || query.contains('schedule')) {
        return '''**How to Book Services in SerBisU:**

1. **Find a Provider**: Browse categories or search for specific services
2. **View Provider Details**: Tap on any provider card to see their profile
3. **Check Availability**: Look for the online status (🟢 Online / 🔴 Offline)
4. **Contact Provider**: Use the messaging feature to discuss your needs
5. **Schedule Service**: Follow the booking process to set up your appointment
6. **Track Progress**: Monitor your booking status in the app

**Available Categories**: ${appData['categories']}
**Total Providers**: ${appData['providerCount']} verified service providers

Need help with any specific step?''';
      } else if (query.contains('search') || query.contains('find')) {
        return '''**How to Search in SerBisU:**

**Search Methods:**
• **Search Bar**: Type any service name (e.g., "plumbing", "cleaning")
• **Browse Categories**: Tap on service categories like Maintenance, Cleaning
• **All Providers**: View complete listings in "All Providers" section
• **Filters**: Use filters to narrow by rating, distance, or service type

**Popular Services**: ${appData['popularServices']}

**Pro Tips:**
• Use specific keywords for better results
• Check provider ratings before booking
• Use location services for nearby providers
• Save favorites for repeat bookings''';
      } else if (query.contains('message') || query.contains('chat')) {
        return '''**How to Message Providers in SerBisU:**

1. **Select Provider**: Tap on any provider card
2. **Tap Message**: Look for the message/chat button
3. **Start Conversation**: Type your message and send
4. **Real-time Chat**: Get instant responses from providers
5. **Share Details**: Discuss your specific needs and requirements

**Features:**
• Real-time messaging
• File sharing (photos, documents)
• Message history
• Online status indicators

**Tips for Better Communication:**
• Be clear about your requirements
• Share photos if helpful
• Ask about availability and pricing
• Be specific about timing''';
      } else if (query.contains('favorite')) {
        return '''**How to Use Favorites in SerBisU:**

1. **Find Providers**: Browse or search for service providers
2. **Tap Heart Icon**: Look for the favorite button on provider cards
3. **Save to Favorites**: Tap to add providers to your favorites
4. **Access Favorites**: Go to your profile to view saved providers
5. **Quick Booking**: Book directly from your favorites list

**Benefits:**
• Quick access to preferred providers
• Faster repeat bookings
• Personalized recommendations
• Easy provider management''';
      }
    } else if (query.contains('what is') || query.contains('what are')) {
      if (query.contains('rating') || query.contains('review')) {
        return '''**Ratings & Reviews in SerBisU:**

**How Ratings Work:**
• **Provider Ratings**: Based on completed services and customer feedback
• **5-Star System**: Easy to understand rating scale
• **Review System**: Detailed feedback from previous customers
• **Verified Reviews**: Only from actual service completions

**How to Rate:**
1. Complete your service
2. Go to your booking history
3. Tap "Rate & Review"
4. Give your rating and write a review
5. Submit your feedback

**Why Ratings Matter:**
• Help other homeowners choose quality providers
• Encourage excellent service
• Build trust in the platform
• Improve overall service quality''';
      } else if (query.contains('service')) {
        return '''**Services Available in SerBisU:**

**Service Categories**: ${appData['categories']}

**Popular Services**: ${appData['popularServices']}

**How Services Work:**
• **Browse by Category**: Find services organized by type
• **Search Specific Services**: Use keywords to find exactly what you need
• **Provider Matching**: Get matched with qualified service providers
• **Quality Assurance**: All providers are verified and rated

**Service Types Include:**
• Home maintenance and repairs
• Cleaning services
• Home improvement projects
• Handyman services
• Specialized trades

**Total Providers**: ${appData['providerCount']} verified service providers available''';
      }
    }

    // Default response for app feature queries
    return '''**SerBisU App Features:**

**Core Features:**
• **Service Discovery**: Browse categories and search for services
• **Provider Matching**: Find qualified, verified service providers
• **Real-time Messaging**: Chat directly with providers
• **Location Services**: Find providers near you
• **Rating System**: See provider ratings and reviews
• **Favorites**: Save your preferred providers
• **Booking Management**: Track your appointments

**Available Categories**: ${appData['categories']}
**Popular Services**: ${appData['popularServices']}
**Total Providers**: ${appData['providerCount']}

Need help with a specific feature? Just ask!''';
  }

  /// Get app context data for AI responses
  Future<Map<String, dynamic>> _getAppContextData() async {
    try {
      debugPrint('Getting app context data...');

      // Get categories
      final categoriesSnapshot = await FirebaseFirestore.instance
          .collection('categories')
          .where('active', isEqualTo: true)
          .limit(10)
          .get();

      final categories = categoriesSnapshot.docs
          .map((doc) => doc.data()['name'] ?? 'Unknown')
          .toList();

      // Get service providers count
      final providersSnapshot = await FirebaseFirestore.instance
          .collection('service_providers')
          .where('status', isEqualTo: 'verified')
          .get();

      // Get popular services
      final servicesSnapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .limit(5)
          .get();

      final popularServices = servicesSnapshot.docs
          .map((doc) => doc.data()['name'] ?? 'Unknown')
          .toList();

      return {
        'categories': categories.isNotEmpty
            ? categories.join(', ')
            : 'Maintenance, Cleaning, Home Improvement',
        'providerCount': providersSnapshot.docs.length,
        'popularServices': popularServices.isNotEmpty
            ? popularServices.join(', ')
            : 'Plumbing, Electrical, Cleaning',
        'appName': 'SerBisU',
        'timestamp': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      debugPrint('Error getting app context data: $e');
      return {
        'categories':
            'Maintenance, Cleaning, Home Improvement, Handyman Services',
        'providerCount': 'Multiple',
        'popularServices': 'Plumbing, Electrical, Cleaning, Painting',
        'appName': 'SerBisU',
        'timestamp': DateTime.now().toIso8601String(),
      };
    }
  }

  /// Get all available service providers from Firestore
  Future<List<Map<String, dynamic>>> _getAllAvailableProviders() async {
    try {
      debugPrint('Getting all available providers...');

      // Get homeowner's current location for distance calculation (optional)
      final homeownerLocation = await _getHomeownerLocation();
      debugPrint('Homeowner location available: ${homeownerLocation != null}');

      // First try to fetch verified and available service providers
      QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
          .instance
          .collection('service_providers')
          .where('status', isEqualTo: 'verified')
          .where('isAvailable', isEqualTo: true)
          .limit(100)
          .get();

      debugPrint(
          'Fetched ${snapshot.docs.length} providers with isAvailable=true from Firestore');

      // If no providers found with isAvailable=true, try fetching all verified providers
      if (snapshot.docs.isEmpty) {
        debugPrint(
            'No providers with isAvailable=true, fetching all verified providers...');
        snapshot = await FirebaseFirestore.instance
            .collection('service_providers')
            .where('status', isEqualTo: 'verified')
            .limit(100)
            .get();
        debugPrint(
            'Fetched ${snapshot.docs.length} verified providers from Firestore');
      }

      final List<Map<String, dynamic>> allProviders = [];

      for (final doc in snapshot.docs) {
        final data = doc.data();

        // Extract provider coordinates for distance calculation (if location available)
        double? distanceKm;
        if (homeownerLocation != null) {
          final providerCoords = _extractProviderCoordinates(data);
          if (providerCoords != null) {
            distanceKm = _distanceKm(
                homeownerLocation['lat']!,
                homeownerLocation['lng']!,
                providerCoords['lat']!,
                providerCoords['lng']!);
          }
        }

        allProviders.add({
          'id': doc.id,
          'name':
              data['personalInfo']?['fullName'] ?? data['name'] ?? 'Unknown',
          'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
          'rating': (data['rating'] is num)
              ? (data['rating'] as num).toDouble()
              : 4.8,
          'address': data['personalInfo']?['address'] ??
              data['location']?['address'] ??
              'Location not available',
          'distanceKm': distanceKm,
          'isOnline': data['isOnline'] ?? false,
          'lastSeen': data['lastSeen'],
          'experience': data['serviceInfo']?['experience'] ?? 'Not specified',
          'skills': data['skills'] ?? [],
          'orders': data['orders'] ?? 0,
          'isAvailable': data['isAvailable'] ?? true,
        });
      }

      // Sort by rating (highest first) if no location, or by distance if location available
      if (homeownerLocation != null) {
        allProviders.sort((a, b) {
          final aDistance = a['distanceKm'] as double?;
          final bDistance = b['distanceKm'] as double?;
          if (aDistance == null && bDistance == null) return 0;
          if (aDistance == null) return 1;
          if (bDistance == null) return -1;
          return aDistance.compareTo(bDistance);
        });
      } else {
        allProviders.sort(
            (a, b) => (b['rating'] as double).compareTo(a['rating'] as double));
      }

      debugPrint('Found ${allProviders.length} available providers');
      // Return top 10 providers
      final result = allProviders.take(10).toList();
      debugPrint('Returning ${result.length} providers');
      return result;
    } catch (e) {
      debugPrint('Error fetching nearest providers: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Get.back(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF003B73).withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.smart_toy_rounded,
                color: Color(0xFF003B73),
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fixie AI',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF003B73),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF00F5A0),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'AI Assistant',
                        style: GoogleFonts.poppins(
                          color: Colors.grey[600],
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _messages.isEmpty
                  ? _buildWelcomeMessage()
                  : ListView.builder(
                      reverse: true,
                      itemCount: _messages.length,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      itemBuilder: (context, index) {
                        return _messages[index];
                      },
                    ),
            ),
            if (_isTyping)
              Container(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF003B73).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF003B73).withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.smart_toy_rounded,
                        size: 20,
                        color: Color(0xFF003B73),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const TypingIndicator(),
                    ),
                  ],
                ),
              ),
            Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: const Color(0xFF003B73).withValues(alpha: 0.1),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Ask Fixie anything...',
                        hintStyle: GoogleFonts.poppins(
                          color: Colors.grey[400],
                          fontSize: 16,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                      ),
                      style: GoogleFonts.poppins(
                        color: Colors.black87,
                        fontSize: 16,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                      maxLines: null,
                      textInputAction: TextInputAction.newline,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    decoration: const BoxDecoration(
                      color: Color(0xFF003B73),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                      onPressed: _sendMessage,
                      padding: const EdgeInsets.all(12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeMessage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight,
            ),
            child: IntrinsicHeight(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 60),
                  // AI Avatar
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF003B73).withValues(alpha: 0.2),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.smart_toy_rounded,
                      size: 56,
                      color: Color(0xFF003B73),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Hello! I\'m Fixie',
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your smart home services assistant',
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Quick Actions
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildQuickAction(
                          'Find available service providers',
                          Icons.people_rounded,
                          () async {
                            setState(() {
                              _isTyping = true;
                            });
                            try {
                              debugPrint(
                                  'Fetching available service providers...');
                              final availableProviders =
                                  await _getAllAvailableProviders();
                              debugPrint(
                                  'Received ${availableProviders.length} providers');

                              String response;

                              if (availableProviders.isEmpty) {
                                response =
                                    "I couldn't find any available service providers at the moment. This might be because:\n\n• No verified providers are currently available\n• There might be a connection issue\n• All providers might be offline\n\n**What you can do:**\n• Check the 'All Providers' section to see all service providers\n• Try again later as providers may become available\n• Contact support if the issue persists";
                              } else {
                                response =
                                    "**✅ Found ${availableProviders.length} Available Service Provider${availableProviders.length > 1 ? 's' : ''}:**\n\n";
                                for (int i = 0;
                                    i < availableProviders.length;
                                    i++) {
                                  final provider = availableProviders[i];
                                  response +=
                                      "**${i + 1}. ${provider['name']}**\n";
                                  response += "━━━━━━━━━━━━━━━━━━━━\n";
                                  response +=
                                      "• **Service Type**: ${provider['serviceType']}\n";
                                  response +=
                                      "• **Rating**: ${provider['rating'].toStringAsFixed(1)} ⭐\n";
                                  response +=
                                      "• **Experience**: ${provider['experience']}\n";
                                  response +=
                                      "• **Orders Completed**: ${provider['orders']}\n";
                                  response +=
                                      "• **Status**: ${provider['isOnline'] ? '🟢 Online' : '🔴 Offline'}\n";
                                  if (provider['distanceKm'] != null) {
                                    response +=
                                        "• **Distance**: ${(provider['distanceKm'] as double).toStringAsFixed(1)} km away\n";
                                  }
                                  response +=
                                      "• **Address**: ${provider['address']}\n";
                                  if (provider['skills'] is List &&
                                      (provider['skills'] as List).isNotEmpty) {
                                    response +=
                                        "• **Skills**: ${(provider['skills'] as List).take(3).join(', ')}${(provider['skills'] as List).length > 3 ? '...' : ''}\n";
                                  }
                                  response += "\n";
                                }
                                response += "━━━━━━━━━━━━━━━━━━━━\n\n";
                                response +=
                                    "💡 **Tip**: You can view more details about any provider by going to the 'All Providers' section in the app.";
                              }

                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(response);
                                });
                              }
                            } catch (e) {
                              debugPrint('Error in quick action: $e');
                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(
                                      "Sorry, I encountered an error while fetching service providers: ${e.toString()}\n\nPlease try again or check your internet connection.");
                                });
                              }
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildQuickAction(
                          'How to use the app',
                          Icons.help_outline_rounded,
                          () async {
                            setState(() {
                              _isTyping = true;
                            });
                            try {
                              final response = '''
# 📱 How to Use SerBisU App

## **Getting Started**
• Open the app and create your account
• Set your location for accurate service provider matching
• Complete your profile with contact information

## **Finding Service Providers**
• **Browse Categories**: Tap on service categories (Maintenance, Cleaning, etc.)
• **Search Services**: Use the search bar to find specific services
• **View All Providers**: Check the "All Providers" section for complete listings
• **Filter Results**: Use filters to narrow down by rating, distance, or service type

## **Booking Services**
• **Select Provider**: Tap on any provider card to view details
• **Check Availability**: See provider's online status and last seen
• **View Ratings**: Check ratings, reviews, and completed orders
• **Contact Provider**: Use the messaging feature to discuss your needs
• **Book Service**: Follow the booking process to schedule your service

## **Managing Your Bookings**
• **View Schedule**: Check your upcoming appointments
• **Track Progress**: Monitor booking status
• **Rate & Review**: Provide feedback after service completion

## **Key Features**
• **Real-time Messaging**: Chat with service providers instantly
• **Location Services**: Find providers near you
• **Rating System**: See provider ratings and reviews
• **Favorites**: Save your preferred providers
• **Search**: Find specific services quickly

## **💡 Pro Tips:**
• Keep your location updated for better matches
• Read provider reviews before booking
• Communicate clearly about your needs
• Rate providers after service completion
• Use the favorites feature for repeat bookings

Need help with any specific feature? Just ask me!''';

                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(response);
                                });
                              }
                            } catch (e) {
                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(
                                      "Sorry, I encountered an error. Please try again.");
                                });
                              }
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildQuickAction(
                          'Report scam or get help',
                          Icons.security_rounded,
                          () async {
                            setState(() {
                              _isTyping = true;
                            });
                            try {
                              final response =
                                  '''**🚨 Scam Reporting & Safety in SerBisU**

**How to Report Scams:**
1. **Go to Settings** → Tap the profile icon in the app
2. **Find "Customer Support"** → Look for the support/help section
3. **Select "Report Issue"** → Choose the appropriate category
4. **Fill Report Form** → Provide details about the scam
5. **Submit Report** → Our team will investigate immediately

**What to Report:**
• Fake service providers
• Fraudulent requests for money
• Suspicious behavior
• Unauthorized charges
• Phishing attempts

**Safety Tips:**
• Only communicate through SerBisU's messaging system
• Never share personal financial information
• Verify provider credentials before booking
• Report suspicious activity immediately
• Use SerBisU's secure payment system

**Emergency Contact:**
• Use the "Report Scam" button in settings
• Contact customer support through the app
• Include screenshots and details

**Remember:** SerBisU will never ask for your password or payment details outside the app!

**Need immediate help?** Go to Settings → Customer Support → Live Chat''';

                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(response);
                                });
                              }
                            } catch (e) {
                              if (mounted) {
                                setState(() {
                                  _isTyping = false;
                                  _addAIResponse(
                                      "Sorry, I encountered an error. Please try again.");
                                });
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickAction(String text, IconData icon, [VoidCallback? onTap]) {
    return InkWell(
      onTap: onTap ??
          () {
            _messageController.text = text;
            _sendMessage();
          },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF003B73).withValues(alpha: 0.15),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: const Color(0xFF003B73),
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                text,
                style: GoogleFonts.poppins(
                  color: const Color(0xFF003B73),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.grey[400],
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final userMessage = _messageController.text;
    _messageController.clear();

    setState(() {
      _messages.insert(
        0,
        ChatMessage(
          text: userMessage,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
      _isTyping = true;
    });

    try {
      String response;

      // Check if user is asking about service providers or nearest providers
      final lowerMessage = userMessage.toLowerCase().trim();
      debugPrint('User message: "$lowerMessage"');

      // More comprehensive detection
      final isProviderQuery = lowerMessage.contains('service provider') ||
          lowerMessage.contains('nearest') ||
          lowerMessage.contains('nearby') ||
          lowerMessage.contains('close') ||
          lowerMessage.contains('distance') ||
          lowerMessage.contains('provider') ||
          lowerMessage.contains('available') ||
          lowerMessage.contains('find') ||
          lowerMessage.contains('show me') ||
          lowerMessage.contains('i want service provider') ||
          lowerMessage.contains('is there any service provider') ||
          lowerMessage.contains('any service provider available') ||
          lowerMessage == 'i want service provider' ||
          lowerMessage == 'is there any service provider available?';

      // Check for specific app feature queries
      final isAppFeatureQuery = lowerMessage.contains('how to') ||
          lowerMessage.contains('how do i') ||
          lowerMessage.contains('what is') ||
          lowerMessage.contains('what are') ||
          lowerMessage.contains('booking') ||
          lowerMessage.contains('schedule') ||
          lowerMessage.contains('message') ||
          lowerMessage.contains('chat') ||
          lowerMessage.contains('favorite') ||
          lowerMessage.contains('rating') ||
          lowerMessage.contains('review') ||
          lowerMessage.contains('search') ||
          lowerMessage.contains('filter') ||
          lowerMessage.contains('category') ||
          lowerMessage.contains('service') ||
          lowerMessage.contains('app') ||
          lowerMessage.contains('feature');

      // Check for general conversation
      final isGeneralChat = lowerMessage.contains('hi') ||
          lowerMessage.contains('hello') ||
          lowerMessage.contains('hey') ||
          lowerMessage.contains('good morning') ||
          lowerMessage.contains('good afternoon') ||
          lowerMessage.contains('good evening') ||
          lowerMessage.contains('how are you') ||
          lowerMessage.contains('what\'s up') ||
          lowerMessage.contains('thanks') ||
          lowerMessage.contains('thank you') ||
          lowerMessage.contains('bye') ||
          lowerMessage.contains('goodbye');

      // Check for scam-related queries
      final isScamQuery = lowerMessage.contains('scam') ||
          lowerMessage.contains('fraud') ||
          lowerMessage.contains('fake') ||
          lowerMessage.contains('report') ||
          lowerMessage.contains('complaint') ||
          lowerMessage.contains('problem') ||
          lowerMessage.contains('issue') ||
          lowerMessage.contains('customer support') ||
          lowerMessage.contains('help') ||
          lowerMessage.contains('contact');

      // Check for non-home service requests
      final isNonServiceRequest = lowerMessage.contains('money') ||
          lowerMessage.contains('give me') ||
          lowerMessage.contains('loan') ||
          lowerMessage.contains('cash') ||
          lowerMessage.contains('pay') ||
          lowerMessage.contains('buy') ||
          lowerMessage.contains('sell') ||
          lowerMessage.contains('job') ||
          lowerMessage.contains('work') ||
          lowerMessage.contains('hire') ||
          lowerMessage.contains('dating') ||
          lowerMessage.contains('relationship') ||
          lowerMessage.contains('weather') ||
          lowerMessage.contains('news') ||
          lowerMessage.contains('sports') ||
          lowerMessage.contains('entertainment') ||
          lowerMessage.contains('gaming') ||
          lowerMessage.contains('shopping') ||
          lowerMessage.contains('travel') ||
          lowerMessage.contains('food') ||
          lowerMessage.contains('restaurant');

      debugPrint('Is provider query: $isProviderQuery');
      debugPrint('Is app feature query: $isAppFeatureQuery');
      debugPrint('Is general chat: $isGeneralChat');
      debugPrint('Is scam query: $isScamQuery');
      debugPrint('Is non-service request: $isNonServiceRequest');
      debugPrint('Waiting for follow-up: $_waitingForFollowUp');

      // Check if this is a follow-up response to a previous question
      if (_waitingForFollowUp && _lastAIResponse != null) {
        debugPrint('Processing follow-up response...');
        response = _handleFollowUpResponse(lowerMessage, _lastAIResponse!);
        _waitingForFollowUp = false;
        _lastAIResponse = null;
      } else if (isScamQuery) {
        debugPrint(
            'Detected scam/support query, providing help information...');
        response = _getScamSupportResponse(lowerMessage);
      } else if (isProviderQuery) {
        debugPrint(
            'Detected provider-related query, fetching available providers...');

        // Add a quick debug response first
        if (lowerMessage.contains('test') || lowerMessage.contains('debug')) {
          response =
              "✅ **Debug: Provider query detected!**\n\nI can see you're asking about service providers. Let me fetch the available ones for you...";
        } else {
          final availableProviders = await _getAllAvailableProviders();
          debugPrint('Found ${availableProviders.length} available providers');

          if (availableProviders.isEmpty) {
            response =
                "I couldn't find any available service providers at the moment. This might be because:\n\n• No verified providers are currently available\n• There might be a connection issue\n• All providers might be offline\n\n**What you can do:**\n• Check the 'All Providers' section to see all service providers\n• Try again later as providers may become available\n• Contact support if the issue persists\n\nWould you like me to help you with anything else about our services?";
          } else {
            response =
                "**✅ Here are ${availableProviders.length} Available Service Provider${availableProviders.length > 1 ? 's' : ''}:**\n\n";
            for (int i = 0; i < availableProviders.length; i++) {
              final provider = availableProviders[i];
              response += "**${i + 1}. ${provider['name']}**\n";
              response += "━━━━━━━━━━━━━━━━━━━━\n";
              response += "• **Service Type**: ${provider['serviceType']}\n";
              response +=
                  "• **Rating**: ${provider['rating'].toStringAsFixed(1)} ⭐\n";
              response += "• **Experience**: ${provider['experience']}\n";
              response += "• **Orders Completed**: ${provider['orders']}\n";
              response +=
                  "• **Status**: ${provider['isOnline'] ? '🟢 Online' : '🔴 Offline'}\n";
              if (provider['distanceKm'] != null) {
                response +=
                    "• **Distance**: ${(provider['distanceKm'] as double).toStringAsFixed(1)} km away\n";
              }
              response += "• **Address**: ${provider['address']}\n";
              if (provider['skills'] is List &&
                  (provider['skills'] as List).isNotEmpty) {
                response +=
                    "• **Skills**: ${(provider['skills'] as List).take(3).join(', ')}${(provider['skills'] as List).length > 3 ? '...' : ''}\n";
              }
              response += "\n";
            }
            response += "━━━━━━━━━━━━━━━━━━━━\n\n";
            response +=
                "💡 **Tip**: You can view more details about any provider by going to the 'All Providers' section in the app.";
          }
        }
      } else if (isGeneralChat) {
        debugPrint('Detected general conversation, responding like a human...');
        response = _getHumanLikeResponse(lowerMessage);
      } else if (isNonServiceRequest) {
        debugPrint('Detected non-service request, politely declining...');
        response = _getPoliteDeclineResponse(lowerMessage);
      } else if (isAppFeatureQuery) {
        debugPrint(
            'Detected app feature query, providing specific guidance...');
        // Provide specific app feature guidance
        try {
          final appData = await _getAppContextData();
          response = _getAppFeatureResponse(lowerMessage, appData);
        } catch (e) {
          debugPrint('Error getting app feature response: $e');
          response =
              "I'd be happy to help you with SerBisU app features! Could you be more specific about what you need help with?";
        }
      } else {
        debugPrint('Using enhanced AI for general query');
        // Get real app data to provide context-aware responses
        try {
          final appData = await _getAppContextData();
          final enhancedPrompt = '''
User Query: "$userMessage"

Context about SerBisU App:
- This is a home services app connecting homeowners with service providers
- Available service categories: ${appData['categories']}
- Total service providers: ${appData['providerCount']}
- Popular services: ${appData['popularServices']}
- App features: Real-time messaging, location-based matching, rating system, favorites

Please provide a helpful, specific response about SerBisU app features and services.
Do not repeat generic welcome messages. Give direct, actionable answers related to home services.
If the user asks about specific services, mention the available categories and how to find providers.
If they ask about booking, explain the process in SerBisU app.
If they ask about features, mention the real features available in this app.
''';
          response = await _gemini.getResponse(enhancedPrompt);
        } catch (e) {
          debugPrint('Error getting app context: $e');
          // Fallback to basic response
          response =
              "I'm sorry, I'm not able to answer that question. 😅\n\nHowever, I can help you with SerBisU home services! Here are some things I can assist you with:\n\n• **Finding Service Providers** - Browse and search for home service professionals\n• **Booking Services** - Schedule appointments with verified providers\n• **App Features** - Learn how to use SerBisU effectively\n• **Home Services** - Get help with plumbing, electrical, cleaning, and more\n\nWhat home service can I help you find today?";
        }
      }

      if (mounted) {
        setState(() {
          _isTyping = false;
          _addAIResponse(response);

          // Check if the response ends with a question to track follow-up
          if (response.contains('?') &&
              (response.contains('What') ||
                  response.contains('Which') ||
                  response.contains('How') ||
                  response.contains('Do you'))) {
            _waitingForFollowUp = true;
            _lastAIResponse = response;
            debugPrint(
                'AI response ends with question, waiting for follow-up...');
          } else {
            _waitingForFollowUp = false;
            _lastAIResponse = null;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isTyping = false;
          _addAIResponse("Sorry, I encountered an error. Please try again.");
        });
      }
    }
  }

  void _addAIResponse(String response) {
    if (mounted) {
      setState(() {
        _messages.insert(
          0,
          ChatMessage(
            text: response,
            isUser: false,
            timestamp: DateTime.now(),
          ),
        );
      });
    }
  }
}

class ChatMessage extends StatelessWidget {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  const ChatMessage({
    super.key,
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF003B73).withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.smart_toy_rounded,
                size: 20,
                color: Color(0xFF003B73),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: isUser ? const Color(0xFF003B73) : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(24),
                  topRight: const Radius.circular(24),
                  bottomLeft: Radius.circular(isUser ? 24 : 8),
                  bottomRight: Radius.circular(isUser ? 8 : 24),
                ),
                border: Border.all(
                  color: isUser
                      ? Colors.transparent
                      : const Color(0xFF003B73).withValues(alpha: 0.1),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser)
                    MarkdownBody(
                      data: text,
                      styleSheet: MarkdownStyleSheet(
                        p: GoogleFonts.poppins(
                          color: Colors.black87,
                          fontSize: 16,
                          height: 1.5,
                        ),
                        strong: GoogleFonts.poppins(
                          color: Colors.black87,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        em: GoogleFonts.poppins(
                          color: Colors.black87,
                          fontSize: 16,
                          fontStyle: FontStyle.italic,
                        ),
                        listBullet: GoogleFonts.poppins(
                          color: Colors.black87,
                          fontSize: 16,
                        ),
                        code: GoogleFonts.poppins(
                          color: const Color(0xFF003B73),
                          fontSize: 14,
                          backgroundColor:
                              const Color(0xFF003B73).withValues(alpha: 0.1),
                        ),
                      ),
                    )
                  else
                    Text(
                      text,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.5,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(timestamp),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: isUser ? Colors.white70 : Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (isUser) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.done_all_rounded,
                          size: 14,
                          color: Colors.white70,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.person_rounded,
                size: 16,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatTime(DateTime timestamp) {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final double offset = (index * 0.3);
            return Container(
              padding: const EdgeInsets.all(4),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.translate(
                offset: Offset(
                  0,
                  sin((_controller.value * 2 * pi) + offset) * 4,
                ),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
