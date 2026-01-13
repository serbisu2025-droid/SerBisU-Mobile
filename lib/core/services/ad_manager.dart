class AdManager {
  static final AdManager _instance = AdManager._internal();
  factory AdManager() => _instance;
  AdManager._internal();

  bool _isAdsFree = false;

  // Check if we should show ads
  bool get shouldShowAds => !_isAdsFree;

  // Set ads free status (e.g., after purchase)
  void setAdsFree(bool value) {
    _isAdsFree = value;
  }
}
