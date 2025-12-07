import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CacheService {
  // Cache duration constants (in minutes)
  static const int _userDataCacheDuration = 30; // 30 minutes
  static const int _bannersCacheDuration = 60; // 1 hour
  static const int _providersCacheDuration = 15; // 15 minutes
  static const int _servicesCacheDuration = 60; // 1 hour
  static const int _categoriesCacheDuration = 120; // 2 hours
  static const int _nearestProvidersCacheDuration = 5; // 5 minutes
  
  // Cache keys for better organization
  static const String _userDataKey = 'user_data';
  static const String _bannersKey = 'banners';
  static const String _providersKey = 'providers';
  static const String _servicesKey = 'services';
  static const String _categoriesKey = 'categories';
  static const String _nearestProvidersKey = 'nearest_providers';
  static const String _servicesMapKey = 'services_map';
  static const String _providerSkillsKey = 'provider_skills';
  static const String _chatRoomsKey = 'chat_rooms';
  static const String _lastCacheUpdateKey = 'last_cache_update';
  
  // Singleton instance
  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();
  
  // SharedPreferences instance
  SharedPreferences? _prefs;
  
  // Initialize SharedPreferences
  Future<void> _initPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
  }
  // Helper method to check if cache is valid
  bool _isCacheValid(int cacheTimestamp, int cacheDurationMinutes) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final cacheAge = now - cacheTimestamp;
    final cacheAgeMinutes = cacheAge / (1000 * 60);
    return cacheAgeMinutes < cacheDurationMinutes;
  }

  // Enhanced cache method with better error handling and persistence
  Future<bool> _setCacheData(String key, Map<String, dynamic> data) async {
    try {
      await _initPrefs();
      final cacheData = {
        'data': data,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'version': '1.0', // For future cache versioning
      };
      final success = await _prefs!.setString(key, jsonEncode(cacheData));
      
      // Update last cache update timestamp
      if (success) {
        await _prefs!.setInt(_lastCacheUpdateKey, DateTime.now().millisecondsSinceEpoch);
      }
      
      return success;
    } catch (e) {
      return false;
    }
  }

  // Enhanced get cache method with better error handling
  Future<Map<String, dynamic>?> _getCacheData(String key, int cacheDurationMinutes) async {
    try {
      await _initPrefs();
      final cacheString = _prefs!.getString(key);
      
      if (cacheString == null) return null;
      
      final cacheData = jsonDecode(cacheString);
      final timestamp = cacheData['timestamp'] as int;
      
      if (_isCacheValid(timestamp, cacheDurationMinutes)) {
        return cacheData['data'] as Map<String, dynamic>;
      } else {
        // Cache expired, remove it
        await _prefs!.remove(key);
        return null;
      }
    } catch (e) {
      // Remove corrupted cache
      try {
        await _prefs!.remove(key);
      } catch (_) {}
      return null;
    }
  }

  // Cache user data with enhanced persistence
  Future<bool> cacheUserData(Map<String, dynamic> userData) async {
    return await _setCacheData(_userDataKey, userData);
  }
  
  // Get cached user data with enhanced validation
  Future<Map<String, dynamic>?> getCachedUserData() async {
    return await _getCacheData(_userDataKey, _userDataCacheDuration);
  }
  
  // Cache banner data with enhanced persistence
  Future<bool> cacheBanners(List<Map<String, dynamic>> banners) async {
    return await _setCacheData(_bannersKey, {'banners': banners});
  }
  
  // Get cached banners with enhanced validation
  Future<List<Map<String, dynamic>>?> getCachedBanners() async {
    final cachedData = await _getCacheData(_bannersKey, _bannersCacheDuration);
    if (cachedData != null && cachedData['banners'] != null) {
      final List<dynamic> decoded = cachedData['banners'] as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Cache provider data with enhanced persistence
  Future<bool> cacheProviders(List<Map<String, dynamic>> providers) async {
    return await _setCacheData(_providersKey, {'providers': providers});
  }
  
  // Get cached providers with enhanced validation
  Future<List<Map<String, dynamic>>?> getCachedProviders() async {
    final cachedData = await _getCacheData(_providersKey, _providersCacheDuration);
    if (cachedData != null && cachedData['providers'] != null) {
      final List<dynamic> decoded = cachedData['providers'] as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }
  
  // Cache services data with enhanced persistence
  Future<bool> cacheServices(List<Map<String, dynamic>> services) async {
    return await _setCacheData(_servicesKey, {'services': services});
  }
  
  // Get cached services with enhanced validation
  Future<List<Map<String, dynamic>>?> getCachedServices() async {
    final cachedData = await _getCacheData(_servicesKey, _servicesCacheDuration);
    if (cachedData != null && cachedData['services'] != null) {
      final List<dynamic> decoded = cachedData['services'] as List<dynamic>;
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

  // Cache categories data with enhanced persistence
  Future<bool> cacheCategories(List<Map<String, dynamic>> categories) async {
    return await _setCacheData(_categoriesKey, {'categories': categories});
  }
  
  // Get cached categories with enhanced validation
  Future<List<Map<String, dynamic>>?> getCachedCategories() async {
    final cachedData = await _getCacheData(_categoriesKey, _categoriesCacheDuration);
    if (cachedData != null && cachedData['categories'] != null) {
      final List<dynamic> decoded = cachedData['categories'] as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }

  // Cache nearest providers data with enhanced persistence
  Future<bool> cacheNearestProviders(List<Map<String, dynamic>> providers) async {
    return await _setCacheData(_nearestProvidersKey, {'providers': providers});
  }
  
  // Get cached nearest providers with enhanced validation
  Future<List<Map<String, dynamic>>?> getCachedNearestProviders() async {
    final cachedData = await _getCacheData(_nearestProvidersKey, _nearestProvidersCacheDuration);
    if (cachedData != null && cachedData['providers'] != null) {
      final List<dynamic> decoded = cachedData['providers'] as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    }
    return null;
  }

  // Force refresh all cache (useful for pull-to-refresh)
  Future<bool> clearAllCache() async {
    try {
      await _initPrefs();
      final keys = [
        _userDataKey,
        _bannersKey,
        _providersKey,
        _servicesKey,
        _categoriesKey,
        _nearestProvidersKey,
        _servicesMapKey,
        _providerSkillsKey,
        _chatRoomsKey,
        _lastCacheUpdateKey,
      ];
      
      for (final key in keys) {
        await _prefs!.remove(key);
      }
      
      return true;
    } catch (e) {
        ('Error clearing all cache: $e');
      return false;
    }
  }

  // Clear specific cache types with enhanced error handling
  Future<bool> clearUserDataCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_userDataKey);
    } catch (e) {
        ('Error clearing user data cache: $e');
      return false;
    }
  }

  Future<bool> clearBannersCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_bannersKey);
    } catch (e) {
        ('Error clearing banners cache: $e');
      return false;
    }
  }

  Future<bool> clearProvidersCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_providersKey);
    } catch (e) {
        ('Error clearing providers cache: $e');
      return false;
    }
  }

  Future<bool> clearServicesCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_servicesKey);
    } catch (e) {
        ('Error clearing services cache: $e');
      return false;
    }
  }

  Future<bool> clearCategoriesCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_categoriesKey);
    } catch (e) {
        ('Error clearing categories cache: $e');
      return false;
    }
  }

  Future<bool> clearNearestProvidersCache() async {
    try {
      await _initPrefs();
      return await _prefs!.remove(_nearestProvidersKey);
    } catch (e) {
        ('Error clearing nearest providers cache: $e');
      return false;
    }
  }

  // Get cache statistics and info
  Future<Map<String, dynamic>> getCacheInfo() async {
    try {
      await _initPrefs();
      final lastUpdate = _prefs!.getInt(_lastCacheUpdateKey);
      final keys = _prefs!.getKeys();
      
      return {
        'lastUpdate': lastUpdate,
        'lastUpdateFormatted': lastUpdate != null 
            ? DateTime.fromMillisecondsSinceEpoch(lastUpdate).toString()
            : 'Never',
        'cachedKeys': keys.toList(),
        'cacheSize': keys.length,
      };
    } catch (e) {
        ('Error getting cache info: $e');
      return {};
    }
  }

  // Check if cache exists and is valid
  Future<bool> isCacheValid(String cacheType) async {
    try {
      await _initPrefs();
      final key = _getKeyForCacheType(cacheType);
      if (key == null) return false;
      
      final cacheString = _prefs!.getString(key);
      if (cacheString == null) return false;
      
      final cacheData = jsonDecode(cacheString);
      final timestamp = cacheData['timestamp'] as int;
      final duration = _getDurationForCacheType(cacheType);
      
      return _isCacheValid(timestamp, duration);
    } catch (e) {
      return false;
    }
  }

  // Helper methods for cache type mapping
  String? _getKeyForCacheType(String cacheType) {
    switch (cacheType) {
      case 'userData': return _userDataKey;
      case 'banners': return _bannersKey;
      case 'providers': return _providersKey;
      case 'services': return _servicesKey;
      case 'categories': return _categoriesKey;
      case 'nearestProviders': return _nearestProvidersKey;
      default: return null;
    }
  }

  int _getDurationForCacheType(String cacheType) {
    switch (cacheType) {
      case 'userData': return _userDataCacheDuration;
      case 'banners': return _bannersCacheDuration;
      case 'providers': return _providersCacheDuration;
      case 'services': return _servicesCacheDuration;
      case 'categories': return _categoriesCacheDuration;
      case 'nearestProviders': return _nearestProvidersCacheDuration;
      default: return 0;
    }
  }

  // Test method to verify cache persistence
  Future<bool> testCachePersistence() async {
    try {
      await _initPrefs();
      
      // Store test data
      final testData = {
        'test': 'cache_persistence_test',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'random': DateTime.now().millisecondsSinceEpoch.toString(),
      };
      
      final success = await _setCacheData('test_cache', testData);
      if (!success) return false;
      
      // Verify it was stored
      final retrieved = await _getCacheData('test_cache', 60);
      if (retrieved == null) return false;
      
      // Clean up test data
      await _prefs!.remove('test_cache');
      
      return true;
    } catch (e) {
        ('Cache persistence test failed: $e');
      return false;
    }
  }

  // Method to get cache size in bytes (approximate)
  Future<int> getCacheSize() async {
    try {
      await _initPrefs();
      int totalSize = 0;
      
      for (final key in _prefs!.getKeys()) {
        final value = _prefs!.getString(key);
        if (value != null) {
          totalSize += value.length * 2; // Approximate bytes (UTF-16)
        }
      }
      
      return totalSize;
    } catch (e) {
        ('Error calculating cache size: $e');
      return 0;
    }
  }
}