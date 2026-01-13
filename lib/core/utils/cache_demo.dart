import 'package:flutter/material.dart';
import '../services/cache_service.dart';

/// Demo class to demonstrate cache persistence across app sessions
class CacheDemo {
  static final CacheService _cacheService = CacheService();

  /// Test cache persistence by storing and retrieving data
  static Future<void> demonstrateCachePersistence() async {
      ('=== Cache Persistence Demo ===');
    
    // Test 1: Store some sample data
      ('1. Storing sample data...');
    final sampleUserData = {
      'name': 'John Doe',
      'email': 'john@example.com',
      'lastLogin': DateTime.now().toIso8601String(),
    };
    
    final success = await _cacheService.cacheUserData(sampleUserData);
      ('   User data cached: $success');
    
    // Test 2: Retrieve the data
      ('2. Retrieving cached data...');
    final cachedData = await _cacheService.getCachedUserData();
      ('   Retrieved data: $cachedData');
    
    // Test 3: Get cache info
      ('3. Getting cache information...');
    final cacheInfo = await _cacheService.getCacheInfo();
      ('   Cache info: $cacheInfo');
    
    // Test 4: Test cache validity
        ('4. Testing cache validity...');
    final isValid = await _cacheService.isCacheValid('userData');
      ('   User data cache is valid: $isValid');
    
    // Test 5: Get cache size
      ('5. Getting cache size...');
    final cacheSize = await _cacheService.getCacheSize();
      ('   Cache size: $cacheSize bytes');
    
      ('=== Demo Complete ===');
      ('Note: This data will persist even after the app is closed and reopened!');
  }

  /// Show cache status in a dialog
  static Future<void> showCacheStatusDialog(BuildContext context) async {
    final cacheInfo = await _cacheService.getCacheInfo();
    final cacheSize = await _cacheService.getCacheSize();
    
    showDialog(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cache Status'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Last Update: ${cacheInfo['lastUpdateFormatted'] ?? 'Never'}'),
            Text('Cache Size: ${(cacheSize / 1024).toStringAsFixed(2)} KB'),
            Text('Cached Items: ${cacheInfo['cacheSize'] ?? 0}'),
            const SizedBox(height: 16),
            const Text('Cache Types:'),
            ...(cacheInfo['cachedKeys'] as List<String>? ?? [])
                .map((key) => Text('• $key'))
                ,
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () async {
              await _cacheService.clearAllCache();
              // ignore: use_build_context_synchronously
              Navigator.pop(context);
              // ignore: use_build_context_synchronously
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cache cleared!')),
              );
            },
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );
  }
}
