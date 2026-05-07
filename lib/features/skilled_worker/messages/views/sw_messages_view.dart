import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lottie/lottie.dart';
import 'package:serbisu/features/common/chat/realtime_chat/realtime_chat_view.dart';
import 'package:serbisu/core/services/cache_service.dart';

class SWMessagesScreen extends StatefulWidget {
  const SWMessagesScreen({super.key});

  @override
  State<SWMessagesScreen> createState() => _SWMessagesScreenState();
}

class _SWMessagesScreenState extends State<SWMessagesScreen> {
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
  final Color successColor = const Color(0xFF2E8B57); // Sea green
  final Color warningColor = const Color(0xFFE6A817); // Amber/Gold
  final Color lightAccentColor = const Color(0xFFE1EBF2);
  final Color highlightColor = const Color(0xFF60A3D9); // Sky blue

  // Flag to track if we're loading data
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkForUnreadMessages();
    _loadChatRoomsWithCache();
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
          .where('workerId', isEqualTo: userId)
          .get();

      // Sort locally to avoid requiring complex composite indexes if logic changes in future
      final docs = snapshot.docs.toList();
      
      // Filter out soft-deleted conversations for worker
      final filteredDocs = docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['deletedByWorker'] != true;
      }).toList();

      filteredDocs.sort((a, b) {
        final aData = a.data() as Map<String, dynamic>?;
        final bData = b.data() as Map<String, dynamic>?;
        final aTime = aData?['lastMessageTime'] as Timestamp? ?? Timestamp.now();
        final bTime = bData?['lastMessageTime'] as Timestamp? ?? Timestamp.now();
        return bTime.compareTo(aTime);
      });

      // Cache the new data
      if (filteredDocs.isNotEmpty) {
        await _cacheService.cacheChatRooms(filteredDocs);
        debugPrint('Cached ${filteredDocs.length} chat rooms');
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
          .where('workerId', isEqualTo: currentUser.uid)
          .limit(1)
          .get()
          .then((snapshot) {
        if (snapshot.docs.isNotEmpty) {
          final data = snapshot.docs.first.data();
          debugPrint('Chat room fields: ${data.keys.join(', ')}');
          debugPrint(
              'Has unread field? ${data.containsKey('unreadWorkerMessages')}');
          if (data.containsKey('unreadWorkerMessages')) {
            debugPrint('Unread value: ${data['unreadWorkerMessages']}');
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
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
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
      body: SingleChildScrollView(
        child: Column(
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
                            .where('workerId', isEqualTo: currentUser.uid)
                            .snapshots(),
                        builder: (context, snapshot) {
                          // Filter out soft-deleted conversations for worker
                          final allRooms = snapshot.data?.docs.toList() ?? [];
                          final chatRooms = allRooms.where((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            return data['deletedByWorker'] != true;
                          }).toList();

                          final count = chatRooms.length;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              // ignore: deprecated_member_use
                              color: secondaryColor.withOpacity(0.1),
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
            SizedBox(
              height: MediaQuery.of(context).size.height *
                  0.5, // Set a fixed height
              child: _isLoading
                  ? _buildLoadingShimmer()
                  : StreamBuilder<QuerySnapshot>(
                      stream: _firestore
                          .collection('chat_rooms')
                          .where('workerId', isEqualTo: currentUser.uid)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                              child: Text('Error: ${snapshot.error}'));
                        }

                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            _isLoading) {
                          return _buildLoadingShimmer();
                        }

                        // Filter out soft-deleted conversations for worker
                        final allRooms = snapshot.data?.docs.toList() ?? [];
                        final chatRooms = allRooms.where((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return data['deletedByWorker'] != true;
                        }).toList();

                        // Sort locally
                        chatRooms.sort((a, b) {
                          final aData = a.data() as Map<String, dynamic>?;
                          final bData = b.data() as Map<String, dynamic>?;
                          final aTime = aData?['lastMessageTime'] as Timestamp?;
                          final bTime = bData?['lastMessageTime'] as Timestamp?;
                          if (aTime == null) return 1;
                          if (bTime == null) return -1;
                          return bTime.compareTo(aTime);
                        });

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
                                .where('workerId', isEqualTo: currentUser.uid)
                                .get();

                            // Filter out soft-deleted conversations for worker
                            final allDocs = freshSnapshot.docs.toList();
                            final freshDocs = allDocs.where((doc) {
                              final data = doc.data() as Map<String, dynamic>;
                              return data['deletedByWorker'] != true;
                            }).toList();

                            // Update cache
                            if (freshDocs.isNotEmpty) {
                              await _cacheService
                                  .cacheChatRooms(freshDocs);
                            }

                            setState(() {
                              _isLoading = false;
                            });
                          },
                          color: primaryColor,
                          child: ListView.builder(
                            itemCount: chatRooms.length +
                                1, // +1 for the bottom spacing
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemBuilder: (context, index) {
                              // Add extra space at the bottom
                              if (index == chatRooms.length) {
                                return const SizedBox(height: 100);
                              }

                              final chatRoom = chatRooms[index].data()
                                  as Map<String, dynamic>;
                              final jobId = chatRoom['jobId'];
                              final customerId = chatRoom['customerId'];
                              final lastMessage =
                                  chatRoom['lastMessage'] ?? 'No messages yet';
                              final lastMessageTime =
                                  chatRoom['lastMessageTime'] != null
                                      ? (chatRoom['lastMessageTime']
                                              as Timestamp)
                                          .toDate()
                                      : DateTime.now();
                              final customerName = chatRoom['customerName'] ??
                                  'Unknown Customer';
                              final hasUnread =
                                  chatRoom['unreadWorkerMessages'] != null &&
                                      (chatRoom['unreadWorkerMessages']
                                              as num) >
                                          0;

                              return StreamBuilder<DocumentSnapshot>(
                                stream: _firestore
                                    .collection('homeowners')
                                    .doc(customerId)
                                    .snapshots(),
                                builder: (context, customerSnapshot) {
                                  String profileImageUrl = '';
                                  bool isOnline = false;
                                  DateTime? lastSeen;
                                  if (customerSnapshot.hasData &&
                                      customerSnapshot.data!.exists) {
                                    final customerData = customerSnapshot.data!
                                        .data() as Map<String, dynamic>;
                                    profileImageUrl =
                                        customerData['profileImageUrl'] ??
                                            customerData['profileImage'] ??
                                            '';
                                    isOnline =
                                        customerData['isOnline'] ?? false;
                                    if (customerData['lastSeen'] != null) {
                                      lastSeen = (customerData['lastSeen']
                                              as Timestamp)
                                          .toDate();
                                    }
                                  }

                                  return _buildMessageCard(
                                    context: context,
                                    chatRoomId: chatRooms[index].id,
                                    chatRoomData: chatRoom,
                                    customerName: customerName,
                                    jobId: jobId,
                                    customerId: customerId,
                                    lastMessage: lastMessage,
                                    lastMessageTime: lastMessageTime,
                                    profilePic: profileImageUrl,
                                    hasUnread: hasUnread,
                                    isOnline: isOnline,
                                    lastSeen: lastSeen,
                                    index: index,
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
      ),
    );
  }

  Widget _buildRecentContactsStream() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('chat_rooms')
          .where('workerId', isEqualTo: _auth.currentUser?.uid)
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
              final customerId = chatRoom['customerId'];
              final customerName = chatRoom['customerName'] ?? 'Unknown';
              final hasUnread = chatRoom['unreadWorkerMessages'] != null &&
                  (chatRoom['unreadWorkerMessages'] as num) > 0;
              final chatRoomId = chatRooms[index].id;
              final jobId = chatRoom['jobId'];

              return StreamBuilder<DocumentSnapshot>(
                stream: _firestore
                    .collection('homeowners')
                    .doc(customerId)
                    .snapshots(),
                builder: (context, customerSnapshot) {
                  String profileImageUrl = '';
                  bool isOnline = false;
                  if (customerSnapshot.hasData &&
                      customerSnapshot.data!.exists) {
                    final customerData =
                        customerSnapshot.data!.data() as Map<String, dynamic>;
                    profileImageUrl = customerData['profileImageUrl'] ??
                        customerData['profileImage'] ??
                        '';
                    isOnline = customerData['isOnline'] ?? false;
                  }

                  return GestureDetector(
                    onTap: () {
                      if (hasUnread) {
                        final homeownerId = chatRoom['customerId'] ?? 
                                          chatRoom['homeownerId'] ?? 
                                          chatRoom['userId'] ?? 
                                          chatRoom['customerUid'];
                        final workerId = chatRoom['workerId'];
                        
                        String? unreadField;
                        if (_auth.currentUser?.uid == homeownerId) {
                          unreadField = 'unreadCustomerMessages';
                        } else if (_auth.currentUser?.uid == workerId) {
                          unreadField = 'unreadWorkerMessages';
                        }

                        if (unreadField != null) {
                          _firestore
                              .collection('chat_rooms')
                              .doc(chatRoomId)
                              .update({unreadField: 0});
                        }
                      }

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => RealTimeChatScreen(
                            chatRoomId: chatRoomId,
                            jobId: jobId,
                            otherUserId: customerId,
                            otherUserName: customerName,
                            otherUserProfilePic: profileImageUrl,
                          ),
                        ),
                      );
                    },
                    child: _buildContactAvatar(
                      name: customerName,
                      imageUrl: profileImageUrl,
                      hasUnread: hasUnread,
                      isOnline: isOnline,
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
      height: 120,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
        ),
      ),
    );
  }

  Widget _buildContactAvatar({
    required String name,
    String? imageUrl,
    bool hasUnread = false,
    bool isOnline = false,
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

    return Container(
      width: 70,
      height: 100, // Set explicit height to prevent overflow
      margin: const EdgeInsets.only(right: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Prevent overflow
        mainAxisAlignment:
            MainAxisAlignment.center, // Center content vertically
        children: [
          Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.transparent, width: 0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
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
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : '?',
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
                            displayName.isNotEmpty
                                ? displayName[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ),
                ),
              ),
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
                fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500,
                color: primaryColor,
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageCard({
    required BuildContext context,
    required String chatRoomId,
    required Map<String, dynamic> chatRoomData,
    required String customerName,
    required String jobId,
    required String customerId,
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

    return Dismissible(
      key: Key(chatRoomId),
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
                'Are you sure you want to delete your conversation with $customerName?',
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
        _deleteConversation(chatRoomId);
      },
      child: GestureDetector(
        onTap: () {
        // When opening the chat, mark unread as read
        if (hasUnread) {
          final homeownerId = chatRoomData['customerId'] ?? 
                            chatRoomData['homeownerId'] ?? 
                            chatRoomData['userId'] ?? 
                            chatRoomData['customerUid'];
          final workerId = chatRoomData['workerId'];
          
          String? unreadField;
          if (_auth.currentUser?.uid == homeownerId) {
            unreadField = 'unreadCustomerMessages';
          } else if (_auth.currentUser?.uid == workerId) {
            unreadField = 'unreadWorkerMessages';
          }

          if (unreadField != null) {
            _firestore
                .collection('chat_rooms')
                .doc(chatRoomId)
                .update({unreadField: 0});
          }
        }

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RealTimeChatScreen(
                chatRoomId: chatRoomId,
                jobId: jobId,
                otherUserId: customerId,
                otherUserName: customerName,
                otherUserProfilePic: profilePic,
              ),
            ),
          );
        },
        onLongPress: () {
          _showDeleteDialog(context, chatRoomId, customerName);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.grey.withOpacity(0.1),
              width: 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildProfileImage(profilePic, avatarColor,
                  name: customerName, isOnline: isOnline),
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
                            customerName,
                            style: GoogleFonts.poppins(
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 16,
                              color: primaryColor,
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
                                color: Colors.grey[500],
                                fontSize: 12,
                                fontWeight: FontWeight.normal,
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
                              color: Colors.grey[700],
                              fontSize: 14,
                              fontWeight: hasUnread
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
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
      ),
    );
  }

  Widget _buildProfileImage(String? profilePic, Color avatarColor,
      {required String name, bool isOnline = false}) {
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
                color: Colors.black.withOpacity(0.08),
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 320),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Lottie animation for empty messages
              SizedBox(
                width: 150,
                height: 150,
                child: Lottie.asset(
                  'assets/lottie/Empty box.json',
                  fit: BoxFit.contain,
                  repeat: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No Messages Yet',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your conversations with customers will appear here',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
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

  // Calculate offline duration for homeowners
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

  // Show delete confirmation dialog
  void _showDeleteDialog(
      BuildContext context, String chatRoomId, String customerName) {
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
                'Are you sure you want to delete your conversation with $customerName?',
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

  // Helper for internal state check (syntactic sugar)
  // int get _selectedIndex => widget.selectedIndex;

  // Delete conversation (Soft Delete)
  Future<void> _deleteConversation(String chatRoomId) async {
    try {
      // Get current state of the chat room
      final docRef = _firestore.collection('chat_rooms').doc(chatRoomId);
      final docSnap = await docRef.get();

      if (!docSnap.exists) return;

      final data = docSnap.data() as Map<String, dynamic>;
      final bool deletedByHomeowner = data['deletedByHomeowner'] ?? false;

      if (deletedByHomeowner) {
        // Both users want to delete, perform hard delete
        // First, delete all messages in the chat room
        final messagesSnapshot = await docRef.collection('messages').get();

        final batch = _firestore.batch();
        for (var doc in messagesSnapshot.docs) {
          batch.delete(doc.reference);
        }

        // Also delete the chat room document itself
        batch.delete(docRef);

        // Commit the batch
        await batch.commit();

        debugPrint('Hard deleted conversation as both users requested it');
      } else {
        // Only worker deleting, perform soft delete
        await docRef.update({
          'deletedByWorker': true,
        });
        debugPrint('Soft deleted conversation for worker');
      }

      // Clear cache to ensure UI updates
      try {
        await _cacheService.clearChatRoomsCache();
      } catch (e) {
        debugPrint('Error clearing cache: $e');
      }

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Conversation removed successfully',
              style: GoogleFonts.poppins(
                fontSize: 14,
              ),
            ),
            backgroundColor: successColor,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error deleting conversation: $e');

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to remove conversation: ${e.toString()}',
              style: GoogleFonts.poppins(
                fontSize: 14,
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
