import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'search_results_screen.dart';
import 'all_services_screen.dart';

class SearchScreen extends StatefulWidget {
  final List<String> allServices;
  final Map<String, List<ServiceItem>> allServicesMap;
  final List<Map<String, dynamic>> workers;

  const SearchScreen({
    super.key,
    required this.allServices,
    required this.allServicesMap,
    required this.workers,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<String> _searchSuggestions = [];
  List<String> _recentSearches = [];
  bool _showSuggestions = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _showSuggestions = query.isNotEmpty;
      if (query.isNotEmpty) {
        _searchSuggestions = widget.allServices
            .where((service) => service.toLowerCase().contains(query))
            .take(10) // Limit to 10 suggestions
            .toList();
      } else {
        _searchSuggestions = [];
      }
    });
  }

  Future<void> _loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final recentSearches = prefs.getStringList('recent_searches') ?? [];
      setState(() {
        _recentSearches = recentSearches;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading recent searches: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveRecentSearch(String query) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String> recentSearches =
          prefs.getStringList('recent_searches') ?? [];

      // Remove the query if it already exists
      recentSearches.remove(query);

      // Add to the beginning
      recentSearches.insert(0, query);

      // Keep only the last 10 searches
      if (recentSearches.length > 10) {
        recentSearches = recentSearches.take(10).toList();
      }

      await prefs.setStringList('recent_searches', recentSearches);

      if (mounted) {
        setState(() {
          _recentSearches = recentSearches;
        });
      }
    } catch (e) {
      debugPrint('Error saving recent search: $e');
    }
  }

  Future<void> _logSearchToFirestore(String query) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('search_logs').add({
          'searchTerm': query,
          'timestamp': FieldValue.serverTimestamp(),
          'source': 'homeowner_app',
          'userId': user.uid,
        });
        debugPrint('Search logged to Firestore: $query');
      }
    } catch (e) {
      debugPrint('Error logging search to Firestore: $e');
      // Don't show error to user, just log it
    }
  }

  void _handleSearch(String query) async {
    if (query.trim().isNotEmpty) {
      // Save to recent searches
      await _saveRecentSearch(query.trim());

      // Log search to Firestore for analytics
      await _logSearchToFirestore(query.trim());

      // Find services that match the query
      List<ServiceItem> matchingServices = [];

      widget.allServicesMap.forEach((category, services) {
        for (var service in services) {
          if (service.name.toLowerCase().contains(query.toLowerCase()) ||
              (service.description ?? '')
                  .toLowerCase()
                  .contains(query.toLowerCase()) ||
              category.toLowerCase().contains(query.toLowerCase()) ||
              (service.skills?.any((skill) =>
                      skill.toLowerCase().contains(query.toLowerCase())) ??
                  false)) {
            matchingServices.add(service);
          }
        }
      });

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => SearchResultsScreen(
              searchQuery: query,
              workers: widget.workers,
              matchingServices: matchingServices,
            ),
          ),
        );
      }
    }
  }

  void _selectSuggestion(String suggestion) {
    _searchController.text = suggestion;
    setState(() {
      _showSuggestions = false;
    });
    _handleSearch(suggestion);
  }

  void _selectRecentSearch(String search) {
    _searchController.text = search;
    _handleSearch(search);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af), // #1e40af
                Color(0xFF3b82f6), // #3b82f6
              ],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Search',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            margin: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search for services, workers...',
                hintStyle: GoogleFonts.poppins(color: Colors.grey[400]),
                prefixIcon: Icon(UniconsLine.search, color: Colors.grey[600]),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _showSuggestions = false;
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey[50],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              ),
              onSubmitted: _handleSearch,
              textInputAction: TextInputAction.search,
            ),
          ),

          // Content
          Expanded(
            child: _showSuggestions && _searchSuggestions.isNotEmpty
                ? _buildSearchSuggestions()
                : _buildRecentSearches(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchSuggestions() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _searchSuggestions.length,
      itemBuilder: (context, index) {
        final suggestion = _searchSuggestions[index];
        return ListTile(
          leading: Icon(Icons.search, color: Colors.grey[400], size: 20),
          title: Text(
            suggestion,
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: Colors.black87,
            ),
          ),
          onTap: () => _selectSuggestion(suggestion),
        );
      },
    );
  }

  Widget _buildRecentSearches() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_recentSearches.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No recent searches',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your search history will appear here',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Searches',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.remove('recent_searches');
                  setState(() {
                    _recentSearches = [];
                  });
                },
                child: Text(
                  'Clear',
                  style: GoogleFonts.poppins(
                    color: Colors.red[600],
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _recentSearches.length,
            itemBuilder: (context, index) {
              final search = _recentSearches[index];
              return ListTile(
                leading: Icon(Icons.history, color: Colors.grey[400], size: 20),
                title: Text(
                  search,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                trailing: IconButton(
                  icon: Icon(Icons.close, color: Colors.grey[400], size: 18),
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    List<String> recentSearches =
                        prefs.getStringList('recent_searches') ?? [];
                    recentSearches.remove(search);
                    await prefs.setStringList(
                        'recent_searches', recentSearches);
                    setState(() {
                      _recentSearches = recentSearches;
                    });
                  },
                ),
                onTap: () => _selectRecentSearch(search),
              );
            },
          ),
        ),
      ],
    );
  }
}
