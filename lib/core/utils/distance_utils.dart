import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

/// Shared utilities for distance and coordinate handling.
/// Use these everywhere so a single change applies to all features.
class DistanceUtils {
  DistanceUtils._();

  /// Earth radius used by Geolocator (meters). Exposed for tests.
  static const double earthRadiusMeters = 6371000;

  /// Returns distance in kilometers between two points (Haversine).
  static double distanceInKm(
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
  ) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng) / 1000.0;
  }

  /// Returns true if (lat, lng) is a valid, non-default coordinate.
  /// Rejects (0, 0) and out-of-range values so we never show 0.0 km incorrectly.
  static bool isValidCoordinate(double lat, double lng) {
    const tolerance = 1e-6;
    if (lat.abs() < tolerance && lng.abs() < tolerance) return false;
    if (lat < -90 || lat > 90) return false;
    if (lng < -180 || lng > 180) return false;
    return true;
  }

  /// Normalizes a coordinate map to { 'lat': double, 'lng': double } or null.
  /// Handles GeoPoint, Map with latitude/longitude (or _latitude/_longitude, lat/lng).
  static Map<String, double>? normalizeCoordinateMap(dynamic value) {
    if (value == null) return null;
    if (value is GeoPoint) {
      final lat = value.latitude;
      final lng = value.longitude;
      if (!isValidCoordinate(lat, lng)) return null;
      return {'lat': lat, 'lng': lng};
    }
    if (value is Map) {
      final lat = _readNum(value, ['latitude', '_latitude', 'lat']);
      final lng = _readNum(value, ['longitude', '_longitude', 'lng', 'long']);
      if (lat == null || lng == null) return null;
      final la = lat.toDouble();
      final ln = lng.toDouble();
      if (!isValidCoordinate(la, ln)) return null;
      return {'lat': la, 'lng': ln};
    }
    return null;
  }

  static num? _readNum(Map m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is num) return v;
      if (v is String) {
        final n = num.tryParse(v);
        if (n != null) return n;
      }
    }
    return null;
  }

  /// Extract coordinates from homeowner document map.
  static Map<String, double>? extractHomeownerCoordinates(
      Map<String, dynamic> data) {
    final coords = DistanceUtils.normalizeCoordinateMap(data['coordinates']);
    if (coords != null) return coords;
    final loc = data['location'];
    if (loc is Map) return DistanceUtils.normalizeCoordinateMap(loc);
    return null;
  }

  /// Extract coordinates from skilled worker document map.
  /// Checks: coordinates, location (and nested lat/lng), serviceInfo, businessInfo, serviceArea.center.
  static Map<String, double>? extractWorkerCoordinates(
      Map<String, dynamic> data) {
    final coords = DistanceUtils.normalizeCoordinateMap(data['coordinates']);
    if (coords != null) return coords;

    final loc = data['location'];
    if (loc is Map) {
      final fromLoc = DistanceUtils.normalizeCoordinateMap(loc);
      if (fromLoc != null) return fromLoc;
      final nested = loc['coordinates'];
      final fromNested = DistanceUtils.normalizeCoordinateMap(nested);
      if (fromNested != null) return fromNested;
    }

    final serviceInfo = data['serviceInfo'];
    if (serviceInfo is Map) {
      final si = DistanceUtils.normalizeCoordinateMap(
          serviceInfo['coordinates'] ?? serviceInfo['location']);
      if (si != null) return si;
    }

    final businessInfo = data['businessInfo'];
    if (businessInfo is Map) {
      final bi = DistanceUtils.normalizeCoordinateMap(
          businessInfo['coordinates'] ?? businessInfo['location']);
      if (bi != null) return bi;
    }

    final serviceArea = data['serviceArea'];
    if (serviceArea is Map) {
      final center = serviceArea['center'];
      final c = DistanceUtils.normalizeCoordinateMap(center);
      if (c != null) return c;
    }

    // Legacy locationInfo
    final locationInfo = data['locationInfo'];
    if (locationInfo is Map) {
      final li = DistanceUtils.normalizeCoordinateMap(locationInfo);
      if (li != null) return li;
    }

    return null;
  }
}
