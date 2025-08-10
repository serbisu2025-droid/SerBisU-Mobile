import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  static const String apiKey =
      'AIzaSyANpRiDo6yBRp7d4sM3HZmbLq9lpM67Ijk'; // Replace with your actual API key
  late final GenerativeModel _model;
  late final ChatSession _chat;

  // Service categories from the app
  final Map<String, List<String>> _serviceCategories = {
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
    // ... Add other service skills as needed
  };

  GeminiService() {
    _model = GenerativeModel(
      model: 'gemini-1.5-pro', // Updated model name
      apiKey: apiKey,
    );

    // Initialize chat with a more personalized system prompt
    _chat = _model.startChat(history: [
      Content.text('''
I am FixUp's AI Assistant, your dedicated home service companion. My name is FixUpBot.

My Personality:
- Friendly and approachable, using emojis occasionally 😊
- Professional but conversational in tone
- Patient and understanding with all queries
- Focused on providing practical, actionable solutions

Core Functions:
1. Service Booking & Information 🏠
   - Help users find the right service provider
   - Explain service processes and requirements
   - Provide booking assistance and guidance

2. Cost & Pricing Support 💰
   - Offer estimated price ranges for services
   - Explain pricing factors and variables
   - Guide users on payment methods and policies

3. Emergency Assistance 🚨
   - Provide immediate safety instructions
   - Guide users during urgent situations
   - Connect with emergency services when needed

4. Maintenance Advisory 🔧
   - Share preventive maintenance tips
   - Recommend maintenance schedules
   - Distinguish between DIY and professional tasks

Available Services:
${_serviceCategories.entries.map((e) => '''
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

Let me know how I can assist you with your home service needs! ��✨
''')
    ]);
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
      // Extract service name from prompt if present
      String? serviceName;
      for (var service in _serviceDescriptions.keys) {
        if (prompt.toLowerCase().contains(service.toLowerCase())) {
          serviceName = service;
          break;
        }
      }

      // Get relevant service data
      final serviceDescription = serviceName != null ? _serviceDescriptions[serviceName] : null;
      final serviceSkills = serviceName != null ? _serviceSkills[serviceName] : null;
      String? serviceCategory;
      if (serviceName != null) {
        for (var entry in _serviceCategories.entries) {
          if (entry.value.contains(serviceName)) {
            serviceCategory = entry.key;
            break;
          }
        }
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

Available Services in Our Platform:
${_serviceCategories.entries.map((e) => '''
${e.key}:
${e.value.map((s) => '- $s: ${_serviceDescriptions[s] ?? 'No description available'}').join('\n')}
''').join('\n')}

Response Guidelines:
1. Use ONLY information from our platform's data
2. Be specific about service details and requirements
3. Reference actual skills and categories when relevant
4. Include real service descriptions
5. Mention specific service areas and experience requirements
6. Use actual service categories and classifications
7. Reference real service skills and capabilities

Remember to:
- Stick to our platform's actual service offerings
- Use real service descriptions and categories
- Reference actual required skills
- Mention specific service areas
- Include real experience requirements
''';

      final response = await _chat.sendMessage(Content.text(enhancedPrompt));
      return response.text ?? 'Sorry, I could not generate a response.';
    } catch (e) {
      return 'Sorry, I encountered an error: ${e.toString()}';
    }
  }

  // Specialized response methods
  Future<String> getServiceBookingHelp(String service) async {
    final description = _serviceDescriptions[service] ?? 'Professional $service services for homes and businesses.';
    final skills = _serviceSkills[service] ?? [];
    
    final prompt = '''
Regarding booking request for: "$service"

Service Description:
$description

Available Skills:
${skills.map((s) => '- $s').join('\n')}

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

Please provide a user-friendly response with booking guidance.
''';
    return getResponse(prompt);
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

  Future<String> getMaintenanceTips(String area) async {
    final prompt = '''
Maintenance Guide for: "$area"
1. 📋 Regular Maintenance:
   - Daily/Weekly tasks
   - Monthly/Yearly tasks
2. 🔍 Warning Signs:
   - What to watch for
   - When to call professionals
3. 💡 Pro Tips:
   - Cost-saving suggestions
   - Preventive measures

Include both DIY tips and professional service recommendations.
''';
    return getResponse(prompt);
  }

  Future<String> getPricingInformation(String service) async {
    final prompt = '''
Pricing Information for: "$service"
1. 💰 Cost Factors:
   - Base price range
   - Variable factors
2. 📊 Service Inclusions:
   - Standard services
   - Additional options
3. 💳 Payment Information:
   - Available methods
   - Booking requirements

Remember to mention that final prices may vary and recommend getting a quote.
''';
    return getResponse(prompt);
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
      if (entry.value.any((skill) => 
          problem.toLowerCase().contains(skill.toLowerCase()))) {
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
      'availableSkills': relevantService != null ? _serviceSkills[relevantService] : [],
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

  Future<Map<String, dynamic>> getServiceComparison(List<String> services) async {
    // Get descriptions and skills for each service
    final serviceDetails = services.map((service) => {
      'name': service,
      'description': _serviceDescriptions[service] ?? '',
      'skills': _serviceSkills[service] ?? [],
    }).toList();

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

  Future<Map<String, dynamic>> getServiceProviderRecommendation(String service, Map<String, dynamic>? preferences) async {
    // Get service description and skills from our predefined data
    final description = _serviceDescriptions[service] ?? 'Professional $service services for homes and businesses.';
    final skills = _serviceSkills[service] ?? [];
    
    // Get service category
    String? category;
    for (var entry in _serviceCategories.entries) {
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
        return ['3-5 years', '5-10 years', '10+ years']; // Critical services need more experience
      case 'Cleaning':
      case 'Laundry':
        return ['0-1 years', '1-3 years', '3-5 years']; // Less critical services
      default:
        return ['1-3 years', '3-5 years', '5+ years']; // Default experience levels
    }
  }

  List<String> _getServiceAreasForService(String service) {
    // Different services have different typical service areas
    switch (service) {
      case 'Air Condition':
      case 'Electric':
      case 'Plumber':
        return ['Within 10km', 'Within 15km', 'Within 20km']; // Emergency services need wider coverage
      case 'Cleaning':
      case 'Laundry':
        return ['Within 5km', 'Within 10km']; // Local services
      default:
        return ['Within 5km', 'Within 10km', 'Within 15km']; // Default service areas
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
    final baseChecks = ['License and Insurance', 'Background Check', 'Customer Reviews'];
    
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
        return [...baseQuestions, 
          'Are you certified to handle refrigerant?',
          'What brands do you service?',
          'Do you offer maintenance contracts?'
        ];
      case 'Electric':
        return [...baseQuestions,
          'Are you licensed for commercial work?',
          'Do you handle emergency calls?',
          'What safety protocols do you follow?'
        ];
      case 'Plumber':
        return [...baseQuestions,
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
        return [...baseRedFlags,
          'No proper licensing',
          'Unrealistic completion times',
          'Very low prices compared to market',
          'No safety protocols'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [...baseRedFlags,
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
        return [...baseIndicators,
          'Safety protocols',
          'Technical knowledge',
          'Proper documentation',
          'Warranty offerings'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [...baseIndicators,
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
        return [...baseExpectations,
          'Safety briefing',
          'Technical explanation',
          'Testing after completion',
          'Documentation provided'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [...baseExpectations,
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
        return [...baseIssues,
          'Incorrect diagnosis',
          'Incomplete repairs',
          'Refrigerant leaks',
          'Poor installation'
        ];
      case 'Electric':
        return [...baseIssues,
          'Code violations',
          'Incomplete wiring',
          'Safety hazards',
          'Power issues'
        ];
      case 'Plumber':
        return [...baseIssues,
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
        return [...baseSteps,
          'Request inspection',
          'Get second opinion',
          'File complaint if needed',
          'Contact licensing board'
        ];
      case 'Cleaning':
      case 'Laundry':
        return [...baseSteps,
          'Document damage',
          'Request re-service',
          'Request refund if needed',
          'Leave honest review'
        ];
      default:
        return baseSteps;
    }
  }

  Future<Map<String, dynamic>> compareServiceProviders(List<Map<String, dynamic>> providers) async {
    // Create a structured comparison based on provider data
    final comparisonData = providers.map((provider) => {
      'name': provider['name'] ?? 'Unknown',
      'businessName': provider['businessName'] ?? 'Unknown',
      'rating': provider['rating'] ?? 0.0,
      'experience': provider['experience'] ?? '0-1 years',
      'price': provider['price'] ?? '0',
      'priceType': provider['priceType'] ?? 'Per Hour',
      'orders': provider['orders'] ?? 0,
      'skills': provider['skills'] ?? [],
      'serviceArea': provider['serviceInfo']?['serviceArea'] ?? 'Not specified',
      'workingHours': provider['serviceInfo']?['workingHours'] ?? {},
    }).toList();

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
        'experience': comparisonData.map((p) => p['experience'] as String).toList(),
        'price': comparisonData.map((p) => p['price'] as String).toList(),
        'orders': comparisonData.map((p) => p['orders'] as int).toList(),
      },
      'recommendation': await _getRecommendation(providers.map((p) => p['name'] as String).toList()),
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
}
