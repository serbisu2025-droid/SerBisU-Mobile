import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:serbisu/core/utils/distance_utils.dart';
import 'package:serbisu/core/utils/match_score_utils.dart';
import 'package:serbisu/features/homeowner/search/views/search_filter_view.dart';
import 'package:serbisu/features/homeowner/search/views/worker_details_view.dart';

/// Controller for the service details screen. Manages workers list,
/// filtering, user location, and navigation to worker details.
class ServiceDetailsController extends GetxController {
  /// Arguments passed via Get.arguments when navigating to this screen.
  final RxString serviceName = ''.obs;
  late String iconPath;
  late bool isNetworkImage;
  String? serviceId;
  String? description;

  final RxBool isLoadingWorkers = true.obs;
  final RxBool isLoadingDescription = true.obs;
  final RxList<Map<String, dynamic>> workers = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> filteredWorkers =
      <Map<String, dynamic>>[].obs;
  final Rxn<String> serviceDescription = Rxn<String>();
  final Rxn<Position> userPosition = Rxn<Position>();
  final Rxn<SearchFilterState> lastFilterState = Rxn<SearchFilterState>();

  static const int pageSize = 10;
  final RxInt currentPage = 0.obs;

  List<Map<String, dynamic>> get visibleWorkers {
    final list = filteredWorkers;
    if (list.isEmpty) return [];
    final start = currentPage.value * pageSize;
    if (start >= list.length) return [];
    final end = (start + pageSize).clamp(0, list.length);
    return list.sublist(start, end);
  }

  int get totalPages =>
      filteredWorkers.isEmpty ? 0 : (filteredWorkers.length / pageSize).ceil();

  void nextPage() {
    if (currentPage.value < totalPages - 1) currentPage.value++;
  }

  void previousPage() {
    if (currentPage.value > 0) currentPage.value--;
  }

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments as Map<String, dynamic>?;
    if (args != null) {
      serviceName.value = args['serviceName'] as String? ?? '';
      iconPath = args['iconPath'] as String? ?? '';
      isNetworkImage = args['isNetworkImage'] as bool? ?? false;
      serviceId = args['serviceId'] as String?;
      description = args['description'] as String?;
    } else {
      serviceName.value = '';
      iconPath = '';
      isNetworkImage = false;
    }
    loadServiceDescription();
    // Get user location first (same pattern as dashboard/all_workers), then load workers
    // so workerMapFromData and enrichWorkersWithDistance always have position for distanceKm.
    getUserLocation().then((_) => loadWorkersForService());
  }

  Future<void> getUserLocation() async {
    try {
      final currentPos = await getCurrentPosition();
      if (currentPos != null) {
        userPosition.value = currentPos;
        enrichWorkersWithDistance();
        return;
      }
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data()!;
          final coords = DistanceUtils.extractHomeownerCoordinates(data);
          if (coords != null) {
            userPosition.value = Position(
              latitude: coords['lat']!,
              longitude: coords['lng']!,
              timestamp: DateTime.now(),
              accuracy: 0,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 0,
              speedAccuracy: 0,
            );
            enrichWorkersWithDistance();
          }
        }
      }
    } catch (e) {
      debugPrint('ServiceDetailsController: error getting user location: $e');
    }
  }

  Future<Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
    } catch (e) {
      debugPrint('ServiceDetailsController: error getting position: $e');
      return null;
    }
  }

  void enrichWorkersWithDistance() {
    final pos = userPosition.value;
    if (pos == null || workers.isEmpty) return;
    for (final w in workers) {
      final coords = DistanceUtils.extractWorkerCoordinates(w);
      if (coords != null) {
        w['distanceKm'] = DistanceUtils.distanceInKm(
          pos.latitude,
          pos.longitude,
          coords['lat']!,
          coords['lng']!,
        );
      }
    }
    workers.refresh();
    filteredWorkers.refresh();
  }

  Map<String, dynamic> workerMapFromData(
    String docId,
    Map<String, dynamic> data, [
    dynamic baseRate,
    String rateType = 'Per Hour',
  ]) {
    final priceRate = getPriceRateForService(data, serviceName.value);
    final br = baseRate ?? priceRate?['baseRate'];
    double? rate;
    if (br is num) rate = br.toDouble();
    if (br is String) rate = double.tryParse(br);
    final String priceStr = rate != null ? rate.toStringAsFixed(0) : '0';
    final String priceTypeStr = (priceRate?['rateType'] as String?) ?? rateType;
    double? distanceKm;
    final pos = userPosition.value;
    if (pos != null) {
      final coords = DistanceUtils.extractWorkerCoordinates(data);
      if (coords != null) {
        distanceKm = DistanceUtils.distanceInKm(
          pos.latitude,
          pos.longitude,
          coords['lat']!,
          coords['lng']!,
        );
      }
    }
    final map = <String, dynamic>{
      'id': docId,
      'name': data['personalInfo']?['fullName'] ?? 'Unknown',
      'businessName': data['businessInfo']?['businessName']?.toString() ?? '',
      'serviceType': data['serviceInfo']?['serviceType'] ?? serviceName.value,
      'profileImage': data['profileImage'] ?? '',
      'rating': (data['rating'] ?? 0).toDouble(),
      'isVerified': data['status'] == 'verified',
      'isAvailable': data['isAvailable'] ?? true,
      'experience': data['serviceInfo']?['experience'] ?? 'Beginner',
      'location': data['location'] ?? {},
      'personalInfo': data['personalInfo'] ?? {},
      'serviceInfo': data['serviceInfo'] ?? {},
      'servicePricing': data['servicePricing'] ?? {},
      'priceRate': priceRate,
      'price': priceStr,
      'priceType': priceTypeStr,
    };
    if (distanceKm != null) map['distanceKm'] = distanceKm;
    return map;
  }

  Map<String, dynamic>? getPriceRateForService(
      Map<String, dynamic> workerData, String serviceName) {
    try {
      final dynamic sp = workerData['servicePricing'];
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
              (workerData['priceRate']?['rateType'] as String? ?? 'Per Hour');
          if (baseRate != null) {
            return {
              'baseRate': baseRate,
              'rateType': rateType,
            };
          }
        }
      }
    } catch (_) {}

    final dynamic fallback = workerData['priceRate'];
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

  Future<void> loadWorkersForService() async {
    isLoadingWorkers.value = true;

    try {
      final Map<String, Map<String, dynamic>> idToWorker = {};

      final QuerySnapshot queryA = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .where('serviceInfo.serviceType', isEqualTo: serviceName.value)
          .get();

      for (var doc in queryA.docs) {
        final data = doc.data() as Map<String, dynamic>;
        idToWorker[doc.id] = workerMapFromData(doc.id, data);
      }

      try {
        final QuerySnapshot queryB = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .where('status', isEqualTo: 'verified')
            .where('serviceType', isEqualTo: serviceName.value)
            .get();
        for (var doc in queryB.docs) {
          final data = doc.data() as Map<String, dynamic>;
          idToWorker.putIfAbsent(doc.id, () => workerMapFromData(doc.id, data));
        }
      } catch (_) {}

      try {
        final QuerySnapshot queryC = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .where('status', isEqualTo: 'verified')
            .where('services', arrayContains: serviceName.value)
            .get();
        for (var doc in queryC.docs) {
          final data = doc.data() as Map<String, dynamic>;
          idToWorker.putIfAbsent(doc.id, () => workerMapFromData(doc.id, data));
        }
      } catch (_) {}

      final loaded = idToWorker.values.toList();
      
      // Compute match score and sort
      for (final w in loaded) {
        MatchScoreUtils.computeMatchScore(w);
      }

      // Sort by match score (highest first)
      loaded.sort((a, b) {
        final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
        final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
        return bScore.compareTo(aScore);
      });

      workers.assignAll(loaded);
      filteredWorkers.assignAll(loaded);
      // Re-apply distance when position is available (e.g. workers loaded before location resolved).
      enrichWorkersWithDistance();
    } catch (e) {
      workers.clear();
      filteredWorkers.clear();
    } finally {
      isLoadingWorkers.value = false;
    }
  }

  Future<void> loadServiceDescription() async {
    if (description != null && description!.trim().isNotEmpty) {
      serviceDescription.value = description;
      isLoadingDescription.value = false;
      return;
    }

    isLoadingDescription.value = true;

    try {
      Map<String, dynamic>? serviceData;

      if (serviceId != null && serviceId!.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('services')
            .doc(serviceId)
            .get();
        if (doc.exists) {
          serviceData = doc.data();
        }
      }

      if (serviceData == null) {
        final query = await FirebaseFirestore.instance
            .collection('services')
            .where('name', isEqualTo: serviceName.value)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          serviceData = query.docs.first.data();
        }
      }

      serviceDescription.value = serviceData != null
          ? (serviceData['description'] as String?)
          : null;
    } catch (_) {
      // ignore
    } finally {
      isLoadingDescription.value = false;
    }
  }

  void applyFilters(List<Map<String, dynamic>> filtered, SearchFilterState state) {
    lastFilterState.value = state;
    filteredWorkers.assignAll(filtered);
    currentPage.value = 0;
  }

  List<Map<String, dynamic>> get workersForFilter =>
      workers.isNotEmpty ? workers : filteredWorkers;

  Future<void> openWorkerDetails(Map<String, dynamic> worker) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(worker['id'])
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        final displayPrice = worker['price'];
        final displayPriceType = worker['priceType'];
        final Map<String, dynamic> priceRateForDetails =
            (displayPrice != null && displayPriceType != null)
                ? {
                    'baseRate':
                        double.tryParse(displayPrice.toString()) ?? 0,
                    'rateType': displayPriceType.toString(),
                  }
                : (data['priceRate'] ??
                    getPriceRateForService(data, serviceName.value) ?? {});

        Get.to(
          () => WorkerDetailsScreen(
            worker: {
              'uid': worker['id'],
              'name': worker['name'],
              'serviceType': worker['serviceType'] ?? serviceName,
              'profileImage': worker['profileImage'],
              'rating': worker['rating'],
              'serviceInfo': data['serviceInfo'] ?? {},
              'skills': List<String>.from(data['skills'] ?? []),
              'experience': worker['experience'],
              'priceRate': priceRateForDetails,
              'servicePricing': data['servicePricing'] ?? {},
              'location': data['location'] ?? {},
              'businessInfo': data['businessInfo'] ?? {},
              'personalInfo': data['personalInfo'] ?? {},
              'address': data['personalInfo']?['address'] ??
                  data['location']?['address'] ??
                  '',
              'orders': data['orders'] ?? 0,
              'gallery': data['gallery'] ?? [],
            },
          ),
        );
      } else {
        Get.to(
          () => WorkerDetailsScreen(
            worker: {
              'uid': worker['id'],
              'name': worker['name'],
              'serviceType': worker['serviceType'] ?? serviceName.value,
              'profileImage': worker['profileImage'],
              'rating': worker['rating'],
              'location': worker['location'] ?? {},
              'servicePricing': worker['servicePricing'] ?? {},
              'priceRate': worker['priceRate'],
            },
          ),
        );
      }
    } catch (_) {
      Get.to(
        () => WorkerDetailsScreen(
          worker: {
            'uid': worker['id'],
            'name': worker['name'],
            'serviceType': worker['serviceType'] ?? serviceName.value,
            'profileImage': worker['profileImage'],
            'rating': worker['rating'],
            'location': worker['location'] ?? {},
            'servicePricing': worker['servicePricing'] ?? {},
            'priceRate': worker['priceRate'],
          },
        ),
      );
    }
  }
}
