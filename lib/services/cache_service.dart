import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CacheService {
  // Cache user data
  Future<void> cacheUserData(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(userData));
  }
  
  // Get cached user data
  Future<Map<String, dynamic>?> getCachedUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString('user_data');
    if (userData != null) {
      return jsonDecode(userData);
    }
    return null;
  }
  
  // Cache banner data
  Future<void> cacheBanners(List<Map<String, dynamic>> banners) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('banners', jsonEncode(banners));
  }
  
  // Get cached banners
  Future<List<Map<String, dynamic>>?> getCachedBanners() async {
    final prefs = await SharedPreferences.getInstance();
    final bannersString = prefs.getString('banners');
    if (bannersString != null) {
      final List<dynamic> decoded = jsonDecode(bannersString);
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Cache provider data
  Future<void> cacheProviders(List<Map<String, dynamic>> providers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('providers', jsonEncode(providers));
  }
  
  // Get cached providers
  Future<List<Map<String, dynamic>>?> getCachedProviders() async {
    final prefs = await SharedPreferences.getInstance();
    final providersString = prefs.getString('providers');
    if (providersString != null) {
      final List<dynamic> decoded = jsonDecode(providersString);
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Cache services data
  Future<void> cacheServices(List<Map<String, dynamic>> services) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('services', jsonEncode(services));
  }
  
  // Get cached services
  Future<List<Map<String, dynamic>>?> getCachedServices() async {
    final prefs = await SharedPreferences.getInstance();
    final servicesString = prefs.getString('services');
    if (servicesString != null) {
      final List<dynamic> decoded = jsonDecode(servicesString);
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Cache service categories for service providers
  Future<void> cacheServiceCategories(Map<String, List<String>> categories) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Convert to a format that can be stored in shared preferences
    final Map<String, dynamic> serializableCategories = {};
    categories.forEach((key, value) {
      serializableCategories[key] = value;
    });
    
    await prefs.setString('service_categories', jsonEncode(serializableCategories));
  }
  
  // Get cached service categories
  Future<Map<String, List<String>>?> getCachedServiceCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final categoriesString = prefs.getString('service_categories');
    
    if (categoriesString != null) {
      final Map<String, dynamic> decoded = jsonDecode(categoriesString);
      final Map<String, List<String>> result = {};
      
      decoded.forEach((key, value) {
        if (value is List) {
          result[key] = List<String>.from(value);
        }
      });
      
      return result;
    }
    return null;
  }
  
  // Cache service skills mapping
  Future<void> cacheServiceSkills(Map<String, List<String>> skills) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Convert to a format that can be stored in shared preferences
    final Map<String, dynamic> serializableSkills = {};
    skills.forEach((key, value) {
      serializableSkills[key] = value;
    });
    
    await prefs.setString('service_skills', jsonEncode(serializableSkills));
  }
  
  // Get cached service skills
  Future<Map<String, List<String>>?> getCachedServiceSkills() async {
    final prefs = await SharedPreferences.getInstance();
    final skillsString = prefs.getString('service_skills');
    
    if (skillsString != null) {
      final Map<String, dynamic> decoded = jsonDecode(skillsString);
      final Map<String, List<String>> result = {};
      
      decoded.forEach((key, value) {
        if (value is List) {
          result[key] = List<String>.from(value);
        }
      });
      
      return result;
    }
    return null;
  }
  
  // Cache chat rooms
  Future<void> cacheChatRooms(List<dynamic> chatRooms) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Convert QueryDocumentSnapshot to a serializable format
    final List<Map<String, dynamic>> serializableChatRooms = [];
    
    for (var doc in chatRooms) {
      final data = doc.data() as Map<String, dynamic>;
      // Add the document ID to the data
      data['id'] = doc.id;
      
      // Convert Timestamp objects to ISO strings
      final Map<String, dynamic> serializedData = {};
      data.forEach((key, value) {
        if (value != null && value.runtimeType.toString().contains('Timestamp')) {
          // Convert Firestore Timestamp to ISO string
          serializedData[key] = value.toDate().toIso8601String();
        } else {
          serializedData[key] = value;
        }
      });
      
      serializableChatRooms.add(serializedData);
    }
    
    await prefs.setString('chat_rooms', jsonEncode(serializableChatRooms));
  }
  
  // Get cached chat rooms
  Future<List<Map<String, dynamic>>?> getCachedChatRooms() async {
    final prefs = await SharedPreferences.getInstance();
    final chatRoomsString = prefs.getString('chat_rooms');
    
    if (chatRoomsString != null) {
      final List<dynamic> decoded = jsonDecode(chatRoomsString);
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Clear chat rooms cache
  Future<void> clearChatRoomsCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('chat_rooms');
    // ignore: empty_catches
    } catch (e) {
    }
  }
}