import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';
import '../chat/real_time_chat_screen.dart';
import '../../services/cache_service.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CacheService _cacheService = CacheService();
  
  // Define color scheme variables based on primary color
  final Color primaryColor = const Color(0xFF003B73);
  final Color secondaryColor = const Color(0xFF0074B7);
  final Color accentColor = const Color(0xFFBFD7ED);
  final Color lightBgColor = const Color(0xFFF5F9FF);
  
  // Additional colors for richer design
  final Color successColor = const Color(0xFF2E8B57);  // Sea green
  final Color warningColor = const Color(0xFFE6A817);  // Amber/Gold
  final Color lightAccentColor = const Color(0xFFE1EBF2);
  final Color highlightColor = const Color(0xFF60A3D9);  // Sky blue
  
  // Flag to track if we're loading data
  bool _isLoading = true;
  
  // Timer for real-time updates
  Timer? _updateTimer;
  
  @override
  void initState() {
    super.initState();
    _checkForUnreadMessages();
    _loadChatRoomsWithCache();
    
    // Start timer for real-time updates
    _startUpdateTimer();
    
    // Enable fullscreen mode showing only the top status bar
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top],
    );
  }
  
  // Load chat rooms with cache support
  Future<void> _loadChatRoomsWithCache() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      // Try to load from cache first
      final cachedChatRooms = await _cacheService.getCachedChatRooms();
      if (cachedChatRooms != null && cachedChatRooms.isNotEmpty) {
        // If we have cached data, we can update UI immediately
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        debugPrint('Loaded ${cachedChatRooms.length} chat rooms from cache');
      }
      
      // Then load fresh data from Firestore
      final snapshot = await _firestore
          .collection('chat_rooms')
          .where('customerId', isEqualTo: userId)
          .orderBy('lastMessageTime', descending: true)
          .get();
      
      // Cache the new data
      if (snapshot.docs.isNotEmpty) {
        await _cacheService.cacheChatRooms(snapshot.docs);
        debugPrint('Cached ${snapshot.docs.length} chat rooms');
      }
      
      // Update UI with fresh data
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading chat rooms with cache: $e');
      // If caching fails, make sure we're not stuck in loading state
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  void _checkForUnreadMessages() {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;
      
      _firestore
          .collection('chat_rooms')
          .where('customerId', isEqualTo: currentUser.uid)
          .limit(1)
          .get()
          .then((snapshot) {
            if (snapshot.docs.isNotEmpty) {
              final data = snapshot.docs.first.data();
              debugPrint('Chat room fields: ${data.keys.join(', ')}');
              debugPrint('Has unread field? ${data.containsKey('unreadCustomerMessages')}');
              if (data.containsKey('unreadCustomerMessages')) {
                debugPrint('Unread value: ${data['unreadCustomerMessages']}');
              }
            }
          });
    } catch (e) {
      debugPrint('Error checking for unread messages: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _updateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return const Center(child: Text('Please sign in to view messages'));
    }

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
        automaticallyImplyLeading: false,
        centerTitle: false,
        title: Text(
          'Messages',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 24,
          ),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search conversations...',
                  hintStyle: GoogleFonts.poppins(
                    color: Colors.grey[500],
                    fontSize: 14,
                  ),
                  prefixIcon: Icon(Icons.search, color: secondaryColor),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          
          // Recent contacts section
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 16, bottom: 8),
            child: Row(
              children: [
                Text(
                  'Recent Contacts',
                  style: GoogleFonts.poppins(
                    color: primaryColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {},
                  child: Text(
                    'See All',
                    style: GoogleFonts.poppins(
                      color: secondaryColor,
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildRecentContactsStream(),
          
          // Divider
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(color: Colors.grey[200], height: 1),
          ),
          
          // All conversations header with delete hint
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      'All Conversations',
                      style: GoogleFonts.poppins(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    StreamBuilder<QuerySnapshot>(
                      stream: _firestore
                          .collection('chat_rooms')
                          .where('customerId', isEqualTo: currentUser.uid)
                          .snapshots(),
                      builder: (context, snapshot) {
                        final count = snapshot.data?.docs.length ?? 0;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            // ignore: deprecated_member_use
                            color: secondaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$count',
                            style: GoogleFonts.poppins(
                              color: secondaryColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                // Delete hint text
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.touch_app_outlined,
                        size: 14,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Long press or swipe left to delete a conversation',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontStyle: FontStyle.italic,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // Messages list
          Expanded(
            child: _isLoading 
                ? _buildLoadingShimmer() 
                : StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection('chat_rooms')
                        .where('customerId', isEqualTo: currentUser.uid)
                        .orderBy('lastMessageTime', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }
          
                      if (snapshot.connectionState == ConnectionState.waiting && _isLoading) {
                        return _buildLoadingShimmer();
                      }
          
                      final chatRooms = snapshot.data?.docs ?? [];
          
                      if (chatRooms.isEmpty) {
                        return _buildEmptyState();
                      }
          
                      return RefreshIndicator(
                        onRefresh: () async {
                          // Force refresh and update cache
                          setState(() {
                            _isLoading = true;
                          });
                          
                          // Get fresh data
                          final freshSnapshot = await _firestore
                              .collection('chat_rooms')
                              .where('customerId', isEqualTo: currentUser.uid)
                              .orderBy('lastMessageTime', descending: true)
                              .get();
                              
                          // Update cache
                          if (freshSnapshot.docs.isNotEmpty) {
                            await _cacheService.cacheChatRooms(freshSnapshot.docs);
                          }
                          
                          setState(() {
                            _isLoading = false;
                          });
                        },
                        color: primaryColor,
                        child: ListView.builder(
                          itemCount: chatRooms.length + 1, // +1 for the bottom spacing
                          padding: const EdgeInsets.all(16),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            // Add extra space at the bottom
                            if (index == chatRooms.length) {
                              return const SizedBox(height: 100);
                            }
                            
                            final chatRoom = chatRooms[index].data() as Map<String, dynamic>;
                            final jobId = chatRoom['jobId'];
                            final providerId = chatRoom['providerId'];
                            final lastMessage = chatRoom['lastMessage'] ?? 'No messages yet';
                            final lastMessageTime = chatRoom['lastMessageTime'] != null 
                                ? (chatRoom['lastMessageTime'] as Timestamp).toDate()
                                : DateTime.now();
                            final hasUnread = chatRoom['unreadCustomerMessages'] != null && 
                                (chatRoom['unreadCustomerMessages'] as num) > 0;
                            
                            return FutureBuilder<DocumentSnapshot>(
                              future: _firestore.collection('service_providers').doc(providerId).get(),
                              builder: (context, providerSnapshot) {
                                String providerName = 'Loading...';
                                String? profilePic;
                                bool isOnline = false;
                                DateTime? lastSeen;
                                
                                if (providerSnapshot.hasData && providerSnapshot.data!.exists) {
                                  final providerData = providerSnapshot.data!.data() as Map<String, dynamic>;
                                  final personalInfo = providerData['personalInfo'] as Map<String, dynamic>?;
                                  providerName = personalInfo?['fullName'] ?? chatRoom['providerName'] ?? 'Unknown Provider';
                                  
                                  // Get profile image from the provider data
                                  profilePic = providerData['profileImage'] ?? chatRoom['providerProfilePic'];
                                  
                                  // Get online status and last seen
                                  isOnline = providerData['isOnline'] ?? false;
                                  if (providerData['lastSeen'] != null) {
                                    lastSeen = (providerData['lastSeen'] as Timestamp).toDate();
                                  }
                                } else if (providerSnapshot.hasError) {
                                  providerName = chatRoom['providerName'] ?? 'Unknown Provider';
                                  profilePic = chatRoom['providerProfilePic'];
                                }
          
                                return Dismissible(
                                  key: Key(chatRooms[index].id),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 20.0),
                                    decoration: BoxDecoration(
                                      color: Colors.red[600],
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.delete_forever,
                                          color: Colors.white,
                                          size: 26,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Delete',
                                          style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  confirmDismiss: (direction) async {
                                    // Show confirmation dialog
                                    return await showDialog(
                                      context: context,
                                      builder: (BuildContext dialogContext) {
                                        return AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          title: Text(
                                            'Delete Conversation',
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w600,
                                              color: primaryColor,
                                            ),
                                          ),
                                          content: Text(
                                            'Are you sure you want to delete your conversation with $providerName?',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: Colors.grey[800],
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(false),
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.grey[700],
                                              ),
                                              child: Text(
                                                'Cancel',
                                                style: GoogleFonts.poppins(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(true),
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.red[700],
                                              ),
                                              child: Text(
                                                'Delete',
                                                style: GoogleFonts.poppins(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                  },
                                  onDismissed: (direction) {
                                    // Delete the conversation
                                    _deleteConversation(chatRooms[index].id);
                                  },
                                  child: _buildMessageCard(
                                    context: context,
                                    chatRoomId: chatRooms[index].id,
                                    providerName: providerName,
                                    jobId: jobId,
                                    providerId: providerId,
                                    lastMessage: lastMessage,
                                    lastMessageTime: lastMessageTime,
                                    profilePic: profilePic,
                                    hasUnread: hasUnread,
                                    isOnline: isOnline,
                                    lastSeen: lastSeen,
                                    index: index,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentContactsStream() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('chat_rooms')
          .where('customerId', isEqualTo: _auth.currentUser?.uid)
          .orderBy('lastMessageTime', descending: true)
          .limit(8)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox(height: 100);
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildContactsLoadingShimmer();
        }

        final chatRooms = snapshot.data?.docs ?? [];
        
        if (chatRooms.isEmpty) {
          return SizedBox(
            height: 80,
            child: Center(
              child: Text(
                'No recent conversations',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
              ),
            ),
          );
        }

        return Container(
          height: 120, // Increased height to fix overflow
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: chatRooms.length,
            itemBuilder: (context, index) {
              final chatRoom = chatRooms[index].data() as Map<String, dynamic>;
              final providerId = chatRoom['providerId'];
              final providerName = chatRoom['providerName'] ?? 'Unknown';
              final hasUnread = chatRoom['unreadCustomerMessages'] != null && 
                  (chatRoom['unreadCustomerMessages'] as num) > 0;
              final profilePic = chatRoom['providerProfilePic'];
              final chatRoomId = chatRooms[index].id;
              final jobId = chatRoom['jobId'];

              return FutureBuilder<DocumentSnapshot>(
                future: _firestore.collection('service_providers').doc(providerId).get(),
                builder: (context, providerSnapshot) {
                  String finalProviderName = providerName;
                  String? finalProfilePic = profilePic;
                  bool isOnline = false;
                  DateTime? lastSeen;
                  
                  if (providerSnapshot.hasData && providerSnapshot.data!.exists) {
                    final providerData = providerSnapshot.data!.data() as Map<String, dynamic>;
                    final personalInfo = providerData['personalInfo'] as Map<String, dynamic>?;
                    finalProviderName = personalInfo?['fullName'] ?? providerName;
                    
                    // Get the most up-to-date profile image
                    finalProfilePic = providerData['profileImage'] ?? profilePic;
                    
                    // Get online status and last seen
                    isOnline = providerData['isOnline'] ?? false;
                    if (providerData['lastSeen'] != null) {
                      lastSeen = (providerData['lastSeen'] as Timestamp).toDate();
                    }
                  }

                  return GestureDetector(
                    onTap: () {
                      if (hasUnread) {
                        _firestore
                            .collection('chat_rooms')
                            .doc(chatRoomId)
                            .update({'unreadCustomerMessages': 0});
                      }
                      
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => RealTimeChatScreen(
                            chatRoomId: chatRoomId,
                            jobId: jobId,
                            otherUserId: providerId,
                            otherUserName: finalProviderName,
                            otherUserProfilePic: finalProfilePic,
                          ),
                        ),
                      );
                    },
                    child: _buildContactAvatar(
                      name: finalProviderName, 
                      imageUrl: finalProfilePic, 
                      hasUnread: hasUnread,
                      isOnline: isOnline,
                      lastSeen: lastSeen,
                      index: index,
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildContactsLoadingShimmer() {
    return Container(
      height: 120, // Increased height to match the actual content
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (context, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              width: 70,
              margin: const EdgeInsets.only(right: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min, // Prevent overflow
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 12,
                    width: 50,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContactAvatar({
    required String name, 
    String? imageUrl, 
    bool hasUnread = false,
    bool isOnline = false,
    DateTime? lastSeen,
    int index = 0,
  }) {
    // Create a variety of colors for avatar backgrounds
    final List<Color> avatarColors = [
      accentColor,
      highlightColor,
      const Color(0xFFAED9E0),
      const Color(0xFFFAF3DD),
      const Color(0xFFB8F2E6),
      const Color(0xFFFFD4CA),
    ];
    
    final avatarColor = avatarColors[index % avatarColors.length];
    
    // Get just the first name to avoid overflow
    final displayName = name.split(' ').first;
    
    return Tooltip(
      message: !isOnline && lastSeen != null 
          ? _formatOfflineDuration(lastSeen)
          : isOnline 
              ? 'Online'
              : 'Status unknown',
      child: Container(
        width: 70,
        height: 100, // Set explicit height to prevent overflow
        margin: const EdgeInsets.only(right: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min, // Prevent overflow
          mainAxisAlignment: MainAxisAlignment.center, // Center content vertically
          children: [
          Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: hasUnread ? warningColor : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: imageUrl != null && imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => CircleAvatar(
                          backgroundColor: avatarColor,
                          child: Text(
                            displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),
                      )
                    : CircleAvatar(
                        backgroundColor: avatarColor,
                        child: Text(
                          displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                          ),
                        ),
                      ),
                ),
              ),
              if (hasUnread)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: warningColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              // Online/Offline status dot
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: isOnline ? Colors.green : Colors.grey[400],
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4), // Reduced height
          SizedBox(
            height: 20, // Fixed height for text container
            child: Text(
              displayName,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w500,
                color: hasUnread ? warningColor : primaryColor,
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    ),
    );
  }
  
  Widget _buildMessageCard({
    required BuildContext context,
    required String chatRoomId,
    required String providerName,
    required String jobId,
    required String providerId,
    required String lastMessage, 
    required DateTime lastMessageTime,
    String? profilePic,
    bool hasUnread = false,
    bool isOnline = false,
    DateTime? lastSeen,
    int index = 0,
  }) {
    // Create a variety of colors for avatar backgrounds
    final List<Color> avatarColors = [
      accentColor,
      highlightColor,
      const Color(0xFFAED9E0),
      const Color(0xFFFAF3DD),
      const Color(0xFFB8F2E6),
      const Color(0xFFFFD4CA),
    ];
    
    final avatarColor = avatarColors[index % avatarColors.length];
    
    return GestureDetector(
      onTap: () {
        // When opening the chat, mark unread as read
        if (hasUnread) {
          _firestore
              .collection('chat_rooms')
              .doc(chatRoomId)
              .update({'unreadCustomerMessages': 0});
          debugPrint('Resetting unread counter for chat: $chatRoomId');
        }
        
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RealTimeChatScreen(
              chatRoomId: chatRoomId,
              jobId: jobId,
              otherUserId: providerId,
              otherUserName: providerName,
              otherUserProfilePic: profilePic,
            ),
          ),
        );
      },
      onLongPress: () {
        _showDeleteDialog(context, chatRoomId, providerName);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: hasUnread ? accentColor.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasUnread ? warningColor : Colors.grey.withValues(alpha: 0.1),
            width: hasUnread ? 1 : 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _buildProfileImage(profilePic, avatarColor, name: providerName, isOnline: isOnline),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          providerName,
                          style: GoogleFonts.poppins(
                            fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w500,
                            fontSize: 16,
                            color: hasUnread ? warningColor : primaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _formatTime(lastMessageTime),
                            style: GoogleFonts.poppins(
                              color: hasUnread ? warningColor : Colors.grey[500],
                              fontSize: 12,
                              fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                            ),
                          ),
                          if (!isOnline && lastSeen != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              _formatOfflineDuration(lastSeen),
                              style: GoogleFonts.poppins(
                                color: Colors.grey[400],
                                fontSize: 10,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lastMessage,
                          style: GoogleFonts.poppins(
                            color: hasUnread ? primaryColor : Colors.grey[600],
                            fontSize: 14,
                            fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: warningColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Text(
                              '1',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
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
    );
  }
  
  Widget _buildProfileImage(String? profilePic, Color avatarColor, {required String name, bool isOnline = false}) {
    return Stack(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: avatarColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: profilePic != null && profilePic.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.network(
                    profilePic,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                          ),
                        ),
                      );
                    },
                  ),
                )
              : Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                ),
        ),
        // Online/Offline status dot
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: isOnline ? Colors.green : Colors.grey[400],
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView( // Wrap in SingleChildScrollView to handle potential overflow
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 320), // Add max width constraint
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min, // Ensure column takes minimum space needed
            children: [
              Container(
                padding: const EdgeInsets.all(20), // Slightly smaller padding
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 40, // Slightly smaller icon
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 16), // Reduced spacing
              Text(
                'No Messages Yet',
                style: GoogleFonts.poppins(
                  fontSize: 20, // Slightly smaller font
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 8), // Reduced spacing
              Text(
                'Your conversations with service providers will appear here',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14, // Smaller font size
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16), // Reduced spacing
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildLoadingShimmer() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView.builder(
        itemCount: 5,
        itemBuilder: (_, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Container(
                                width: 120,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                margin: const EdgeInsets.only(bottom: 8, right: 8),
                              ),
                            ),
                            Container(
                              width: 40,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          width: double.infinity,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          margin: const EdgeInsets.only(bottom: 8),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inDays > 7) {
      // Format as MM/DD/YY for older messages
      return '${time.month}/${time.day}/${time.year.toString().substring(2)}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  // Calculate offline duration for service providers
  String _formatOfflineDuration(DateTime? lastSeen) {
    if (lastSeen == null) return 'Unknown';
    
    final now = DateTime.now();
    final difference = now.difference(lastSeen);

    if (difference.inDays > 0) {
      return 'Offline ${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return 'Offline ${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return 'Offline ${difference.inMinutes}m ago';
    } else {
      return 'Just went offline';
    }
  }

  // Start timer for real-time updates
  void _startUpdateTimer() {
    _updateTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted) {
        setState(() {
          // This will trigger a rebuild to update offline durations
        });
      }
    });
  }
  
  // Show delete confirmation dialog
  void _showDeleteDialog(BuildContext context, String chatRoomId, String providerName) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Delete Conversation',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              color: primaryColor,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to delete your conversation with $providerName?',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This action cannot be undone.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.red[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey[700],
              ),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                _deleteConversation(chatRoomId);
                Navigator.of(dialogContext).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.red[700],
              ),
              child: Text(
                'Delete',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  
  // Delete conversation and associated messages
  Future<void> _deleteConversation(String chatRoomId) async {
    try {
      Fluttertoast.showToast(
        msg: 'Deleting conversation...',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: const Color(0xFF003B73),
        textColor: Colors.white,
      );
      
      // First, delete all messages in the chat room
      final messagesSnapshot = await _firestore
          .collection('chat_rooms')
          .doc(chatRoomId)
          .collection('messages')
          .get();
          
      // Use a batch to delete all messages
      final batch = _firestore.batch();
      for (var doc in messagesSnapshot.docs) {
        batch.delete(doc.reference);
      }
      
      // Also delete the chat room document itself
      batch.delete(_firestore.collection('chat_rooms').doc(chatRoomId));
      
      // Commit the batch
      await batch.commit();
      
      // Since we've deleted the chat room from Firestore, we should also clear the cache
      // to ensure it reloads fresh data next time
      try {
        // Instead of trying to filter the cache, let's just clear it completely
        // This is simpler and ensures we don't have stale data
        await _cacheService.clearChatRoomsCache();
        debugPrint('Cleared chat rooms cache after deletion');
      } catch (e) {
        debugPrint('Error clearing cache after deletion: $e');
        // Continue with the process even if cache update fails
      }
      
      Fluttertoast.showToast(
        msg: 'Conversation deleted successfully',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );
    } catch (e) {
      debugPrint('Error deleting conversation: $e');
      
      Fluttertoast.showToast(
        msg: 'Failed to delete conversation: ${e.toString()}',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }
}
