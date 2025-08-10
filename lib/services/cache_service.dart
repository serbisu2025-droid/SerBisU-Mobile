import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

class CacheService {
  // Singleton instance
  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();

  // Constants for cache keys
  static const String _chatRoomsCacheKey = 'cached_chat_rooms';
  static const String _providersCacheKey = 'cached_providers';
  static const String _servicesCacheKey = 'cached_services';
  static const String _bannersCacheKey = 'cached_banners';
  static const String _userDataCacheKey = 'cached_user_data';
  
  // Cache expiration times
  static const int _chatRoomsCacheExpiry = 5; // minutes
  static const int _providersCacheExpiry = 30; // minutes
  static const int _servicesCacheExpiry = 60; // minutes
  static const int _bannersCacheExpiry = 60; // minutes
  static const int _userDataCacheExpiry = 30; // minutes

  // Firestore instance
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Initialize shared preferences
  Future<SharedPreferences> get _prefs async => await SharedPreferences.getInstance();

  // Get application documents directory for larger data
  Future<Directory> get _appDir async => await getApplicationDocumentsDirectory();

  // Cache chat rooms for a user
  Future<void> cacheChatRooms(List<QueryDocumentSnapshot> chatRooms) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      final List<Map<String, dynamic>> serializedData = chatRooms.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        // Add document ID to the data
        return {
          'id': doc.id,
          ...data,
          // Convert Timestamps to ISO strings
          'lastMessageTime': data['lastMessageTime'] != null 
              ? (data['lastMessageTime'] as Timestamp).toDate().toIso8601String() 
              : DateTime.now().toIso8601String(),
          'createdAt': data['createdAt'] != null 
              ? (data['createdAt'] as Timestamp).toDate().toIso8601String() 
              : null,
        };
      }).toList();

      // Store cache timestamp
      final cacheData = {
        'timestamp': DateTime.now().toIso8601String(),
        'data': serializedData,
      };

      // For small data sets, use shared preferences
      if (serializedData.length < 20) {
        final prefs = await _prefs;
        await prefs.setString('${_chatRoomsCacheKey}_$userId', jsonEncode(cacheData));
      } 
      // For larger data sets, store in a file
      else {
        final dir = await _appDir;
        final file = File('${dir.path}/${_chatRoomsCacheKey}_$userId.json');
        await file.writeAsString(jsonEncode(cacheData));
      }

      debugPrint('Chat rooms cached successfully for user: $userId');
    } catch (e) {
      debugPrint('Error caching chat rooms: $e');
    }
  }

  // Get cached chat rooms
  Future<List<Map<String, dynamic>>?> getCachedChatRooms() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return null;

      Map<String, dynamic>? cacheData;
      
      // Try to get from shared preferences first
      final prefs = await _prefs;
      final cachedString = prefs.getString('${_chatRoomsCacheKey}_$userId');
      
      if (cachedString != null) {
        cacheData = jsonDecode(cachedString);
      } else {
        // Try to get from file if not in shared preferences
        final dir = await _appDir;
        final file = File('${dir.path}/${_chatRoomsCacheKey}_$userId.json');
        if (await file.exists()) {
          final fileContent = await file.readAsString();
          cacheData = jsonDecode(fileContent);
        }
      }

      if (cacheData != null) {
        final timestamp = DateTime.parse(cacheData['timestamp']);
        final now = DateTime.now();
        
        // Check if cache is expired
        if (now.difference(timestamp).inMinutes <= _chatRoomsCacheExpiry) {
          final List<dynamic> rawData = cacheData['data'];
          return rawData.map((item) => item as Map<String, dynamic>).toList();
        }
      }
      
      return null; // Cache expired or doesn't exist
    } catch (e) {
      debugPrint('Error getting cached chat rooms: $e');
      return null;
    }
  }

  // Cache providers data
  Future<void> cacheProviders(List<Map<String, dynamic>> providers) async {
    try {
      final cacheData = {
        'timestamp': DateTime.now().toIso8601String(),
        'data': providers,
      };

      final prefs = await _prefs;
      await prefs.setString(_providersCacheKey, jsonEncode(cacheData));
      debugPrint('Providers cached successfully');
    } catch (e) {
      debugPrint('Error caching providers: $e');
    }
  }

  // Get cached providers
  Future<List<Map<String, dynamic>>?> getCachedProviders() async {
    try {
      final prefs = await _prefs;
      final cachedString = prefs.getString(_providersCacheKey);
      
      if (cachedString != null) {
        final cacheData = jsonDecode(cachedString);
        final timestamp = DateTime.parse(cacheData['timestamp']);
        final now = DateTime.now();
        
        if (now.difference(timestamp).inMinutes <= _providersCacheExpiry) {
          final List<dynamic> rawData = cacheData['data'];
          return rawData.map((item) => item as Map<String, dynamic>).toList();
        }
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting cached providers: $e');
      return null;
    }
  }

  // Cache services data
  Future<void> cacheServices(List<Map<String, dynamic>> services) async {
    try {
      final cacheData = {
        'timestamp': DateTime.now().toIso8601String(),
        'data': services,
      };

      final prefs = await _prefs;
      await prefs.setString(_servicesCacheKey, jsonEncode(cacheData));
      debugPrint('Services cached successfully');
    } catch (e) {
      debugPrint('Error caching services: $e');
    }
  }

  // Get cached services
  Future<List<Map<String, dynamic>>?> getCachedServices() async {
    try {
      final prefs = await _prefs;
      final cachedString = prefs.getString(_servicesCacheKey);
      
      if (cachedString != null) {
        final cacheData = jsonDecode(cachedString);
        final timestamp = DateTime.parse(cacheData['timestamp']);
        final now = DateTime.now();
        
        if (now.difference(timestamp).inMinutes <= _servicesCacheExpiry) {
          final List<dynamic> rawData = cacheData['data'];
          return rawData.map((item) => item as Map<String, dynamic>).toList();
        }
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting cached services: $e');
      return null;
    }
  }

  // Cache banners data
  Future<void> cacheBanners(List<Map<String, dynamic>> banners) async {
    try {
      final cacheData = {
        'timestamp': DateTime.now().toIso8601String(),
        'data': banners,
      };

      final prefs = await _prefs;
      await prefs.setString(_bannersCacheKey, jsonEncode(cacheData));
      debugPrint('Banners cached successfully');
    } catch (e) {
      debugPrint('Error caching banners: $e');
    }
  }

  // Get cached banners
  Future<List<Map<String, dynamic>>?> getCachedBanners() async {
    try {
      final prefs = await _prefs;
      final cachedString = prefs.getString(_bannersCacheKey);
      
      if (cachedString != null) {
        final cacheData = jsonDecode(cachedString);
        final timestamp = DateTime.parse(cacheData['timestamp']);
        final now = DateTime.now();
        
        if (now.difference(timestamp).inMinutes <= _bannersCacheExpiry) {
          final List<dynamic> rawData = cacheData['data'];
          return rawData.map((item) => item as Map<String, dynamic>).toList();
        }
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting cached banners: $e');
      return null;
    }
  }

  // Cache user data
  Future<void> cacheUserData(Map<String, dynamic> userData) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      final cacheData = {
        'timestamp': DateTime.now().toIso8601String(),
        'data': userData,
      };

      final prefs = await _prefs;
      await prefs.setString('${_userDataCacheKey}_$userId', jsonEncode(cacheData));
      debugPrint('User data cached successfully for user: $userId');
    } catch (e) {
      debugPrint('Error caching user data: $e');
    }
  }

  // Get cached user data
  Future<Map<String, dynamic>?> getCachedUserData() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return null;

      final prefs = await _prefs;
      final cachedString = prefs.getString('${_userDataCacheKey}_$userId');
      
      if (cachedString != null) {
        final cacheData = jsonDecode(cachedString);
        final timestamp = DateTime.parse(cacheData['timestamp']);
        final now = DateTime.now();
        
        if (now.difference(timestamp).inMinutes <= _userDataCacheExpiry) {
          return cacheData['data'];
        }
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting cached user data: $e');
      return null;
    }
  }

  // Clear all caches
  Future<void> clearAllCaches() async {
    try {
      final userId = _auth.currentUser?.uid;
      final prefs = await _prefs;
      
      // Clear shared preferences caches
      await prefs.remove(_providersCacheKey);
      await prefs.remove(_servicesCacheKey);
      await prefs.remove(_bannersCacheKey);
      
      if (userId != null) {
        await prefs.remove('${_chatRoomsCacheKey}_$userId');
        await prefs.remove('${_userDataCacheKey}_$userId');
      }
      
      // Clear file caches
      final dir = await _appDir;
      if (userId != null) {
        final chatRoomsFile = File('${dir.path}/${_chatRoomsCacheKey}_$userId.json');
        if (await chatRoomsFile.exists()) {
          await chatRoomsFile.delete();
        }
      }
      
      debugPrint('All caches cleared successfully');
    } catch (e) {
      debugPrint('Error clearing caches: $e');
    }
  }
} 