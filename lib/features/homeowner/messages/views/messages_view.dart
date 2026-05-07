import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';
import 'package:lottie/lottie.dart';
import 'package:serbisu/features/common/chat/realtime_chat/realtime_chat_view.dart';
import 'package:serbisu/core/services/cache_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';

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
  final Color successColor = const Color(0xFF2E8B57); // Sea green
  final Color warningColor = const Color(0xFFE6A817); // Amber/Gold
  final Color lightAccentColor = const Color(0xFFE1EBF2);
  final Color highlightColor = const Color(0xFF60A3D9); // Sky blue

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
          _markAllAsRead();
        }
      }

      // Then load fresh data from Firestore
      final snapshot = await _firestore
          .collection('chat_rooms')
          .where(Filter.or(
            Filter('customerId', isEqualTo: userId),
            Filter('homeownerId', isEqualTo: userId),
            Filter('userId', isEqualTo: userId),
            Filter('customerUid', isEqualTo: userId),
          ))
          .get();

      // Sort locally to avoid requiring complex composite indexes
      final docs = snapshot.docs.toList();
      docs.sort((a, b) {
        final aTime = (a.data()['lastMessageTime'] as Timestamp?) ?? Timestamp.now();
        final bTime = (b.data()['lastMessageTime'] as Timestamp?) ?? Timestamp.now();
        return bTime.compareTo(aTime);
      });

      // Cache the new data
      if (docs.isNotEmpty) {
        await _cacheService.cacheChatRooms(docs);
        _markAllAsRead();
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      // If caching fails, make sure we're not stuck in loading state
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Mark all chat rooms as read for the homeowner
  Future<void> _markAllAsRead() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      // We need to check all possible field names for homeownerId
      final fields = ['customerId', 'homeownerId', 'userId', 'customerUid'];

      for (var field in fields) {
        final snapshot = await _firestore
            .collection('chat_rooms')
            .where(field, isEqualTo: userId)
            .where('unreadCustomerMessages', isGreaterThan: 0)
            .get();

        if (snapshot.docs.isNotEmpty) {
          final batch = _firestore.batch();
          for (var doc in snapshot.docs) {
            batch.update(doc.reference, {'unreadCustomerMessages': 0});
          }
          await batch.commit();
        }
      }
    } catch (e) {
      // Error marking as read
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
          debugPrint(
              'Has unread field? ${data.containsKey('unreadCustomerMessages')}');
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
        backgroundColor: const Color(0xFF003B73),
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
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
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
                        .where(Filter.or(
                          Filter('customerId', isEqualTo: _auth.currentUser?.uid),
                          Filter('homeownerId', isEqualTo: _auth.currentUser?.uid),
                          Filter('userId', isEqualTo: _auth.currentUser?.uid),
                          Filter('customerUid', isEqualTo: _auth.currentUser?.uid),
                        ))
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }

                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return _buildLoadingShimmer();
                      }

                      // Sort documents locally in Dart to avoid Firestore index requirements
                      final allRooms = snapshot.data?.docs.toList() ?? [];
                      
                      // Filter out soft-deleted conversations for homeowner
                      final chatRooms = allRooms.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return data['deletedByHomeowner'] != true;
                      }).toList();

                      chatRooms.sort((a, b) {
                        final aTime = (a.data() as Map<String, dynamic>)['lastMessageTime'] as Timestamp?;
                        final bTime = (b.data() as Map<String, dynamic>)['lastMessageTime'] as Timestamp?;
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
                              .where('customerId', isEqualTo: currentUser.uid)
                              .orderBy('lastMessageTime', descending: true)
                              .get();

                          // Update cache
                          if (freshSnapshot.docs.isNotEmpty) {
                            await _cacheService
                                .cacheChatRooms(freshSnapshot.docs);
                          }

                          setState(() {
                            _isLoading = false;
                          });
                        },
                        color: primaryColor,
                        child: ListView.builder(
                          itemCount:
                              chatRooms.length + 1, // +1 for the bottom spacing
                          padding: const EdgeInsets.all(16),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            // Add extra space at the bottom
                            if (index == chatRooms.length) {
                              return const SizedBox(height: 100);
                            }

                            final chatRoom =
                                chatRooms[index].data() as Map<String, dynamic>;
                            final jobId = chatRoom['jobId'];
                            final workerId = chatRoom['workerId'];
                            final lastMessage =
                                chatRoom['lastMessage'] ?? 'No messages yet';
                            final lastMessageTime =
                                chatRoom['lastMessageTime'] != null
                                    ? (chatRoom['lastMessageTime'] as Timestamp)
                                        .toDate()
                                    : DateTime.now();
                            final hasUnread =
                                chatRoom['unreadCustomerMessages'] != null &&
                                    (chatRoom['unreadCustomerMessages']
                                            as num) >
                                        0;

                             return StreamBuilder<DocumentSnapshot>(
                               stream: _firestore
                                   .collection('skilled_workers')
                                   .doc(workerId)
                                   .snapshots(),
                               builder: (context, workerSnapshot) {
                                 String workerName = 'Loading...';
                                 String? profilePic;
                                 bool isOnline = false;
                                 DateTime? lastSeen;

                                 if (workerSnapshot.hasData &&
                                     workerSnapshot.data!.exists) {
                                   final workerData = workerSnapshot.data!.data()
                                       as Map<String, dynamic>;
                                   final personalInfo =
                                       workerData['personalInfo']
                                           as Map<String, dynamic>?;
                                   workerName = personalInfo?['fullName'] ??
                                       chatRoom['workerName'] ??
                                       'Unknown Worker';

                                   // Get profile image from the worker data
                                   profilePic = workerData['profileImage'] ??
                                       chatRoom['workerProfilePic'];

                                   // Get online status and last seen
                                   isOnline = workerData['isOnline'] ?? false;
                                   if (workerData['lastSeen'] != null) {
                                     lastSeen =
                                         (workerData['lastSeen'] as Timestamp)
                                             .toDate();
                                   }
                                 } else if (workerSnapshot.hasError) {
                                   workerName = chatRoom['workerName'] ??
                                       'Unknown Worker';
                                   profilePic = chatRoom['workerProfilePic'];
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          title: Text(
                                            'Delete Conversation',
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w600,
                                              color: primaryColor,
                                            ),
                                          ),
                                          content: Text(
                                            'Are you sure you want to delete your conversation with $workerName?',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: Colors.grey[800],
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(dialogContext)
                                                      .pop(false),
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    Colors.grey[700],
                                              ),
                                              child: Text(
                                                'Cancel',
                                                style: GoogleFonts.poppins(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(dialogContext)
                                                      .pop(true),
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    Colors.red[700],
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
                                    chatRoomData: chatRoom,
                                    workerName: workerName,
                                    jobId: jobId,
                                    workerId: workerId,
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
          .where(Filter.or(
            Filter('customerId', isEqualTo: _auth.currentUser?.uid),
            Filter('homeownerId', isEqualTo: _auth.currentUser?.uid),
            Filter('userId', isEqualTo: _auth.currentUser?.uid),
            Filter('customerUid', isEqualTo: _auth.currentUser?.uid),
          ))
          .limit(20) // Get more items and sort locally
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox(height: 100);
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildContactsLoadingShimmer();
        }

        // Sort documents locally to avoid index requirements
        final allRooms = snapshot.data?.docs.toList() ?? [];

        // Filter out soft-deleted conversations for homeowner
        final chatRooms = allRooms.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return data['deletedByHomeowner'] != true;
        }).toList();

        chatRooms.sort((a, b) {
          final aTime = (a.data() as Map<String, dynamic>)['lastMessageTime'] as Timestamp?;
          final bTime = (b.data() as Map<String, dynamic>)['lastMessageTime'] as Timestamp?;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        // Limit locally
        final limitedRooms = chatRooms.take(8).toList();

        if (limitedRooms.isEmpty) {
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
            itemCount: limitedRooms.length,
            itemBuilder: (context, index) {
              final chatRoom = limitedRooms[index].data() as Map<String, dynamic>;
              final workerId = chatRoom['workerId'];
              final workerName = chatRoom['workerName'] ?? 'Unknown';
              final hasUnread = chatRoom['unreadCustomerMessages'] != null &&
                  (chatRoom['unreadCustomerMessages'] as num) > 0;
              final profilePic = chatRoom['workerProfilePic'];
              final chatRoomId = limitedRooms[index].id;
              final jobId = chatRoom['jobId'];

              return StreamBuilder<DocumentSnapshot>(
                stream: _firestore
                    .collection('skilled_workers')
                    .doc(workerId)
                    .snapshots(),
                builder: (context, workerSnapshot) {
                  String finalWorkerName = workerName;
                  String? finalProfilePic = profilePic;
                  bool isOnline = false;
                  DateTime? lastSeen;

                  if (workerSnapshot.hasData && workerSnapshot.data!.exists) {
                    final workerData =
                        workerSnapshot.data!.data() as Map<String, dynamic>;
                    final personalInfo =
                        workerData['personalInfo'] as Map<String, dynamic>?;
                    finalWorkerName = personalInfo?['fullName'] ?? workerName;

                    // Get the most up-to-date profile image
                    finalProfilePic = workerData['profileImage'] ?? profilePic;

                    // Get online status and last seen
                    isOnline = workerData['isOnline'] ?? false;
                    if (workerData['lastSeen'] != null) {
                      lastSeen = (workerData['lastSeen'] as Timestamp).toDate();
                    }
                  }

                  return GestureDetector(
                    onTap: () {
                      if (hasUnread) {
                        final homeownerId = chatRoom['customerId'] ?? 
                                          chatRoom['homeownerId'] ?? 
                                          chatRoom['userId'] ?? 
                                          chatRoom['customerUid'];
                        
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
                            otherUserId: workerId,
                            otherUserName: finalWorkerName,
                            otherUserProfilePic: finalProfilePic,
                          ),
                        ),
                      );
                    },
                    child: _buildContactAvatar(
                      name: finalWorkerName,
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
                    border: Border.all(
                      color: Colors.transparent,
                      width: 0,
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
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Container(color: Colors.white),
                            ),
                            errorWidget: (_, __, ___) => CircleAvatar(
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
                // Unread bubble removed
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
                  fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500,
                  color: primaryColor,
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
    required Map<String, dynamic> chatRoomData,
    required String workerName,
    required String jobId,
    required String workerId,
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
          final homeownerId = chatRoomData['customerId'] ?? 
                            chatRoomData['homeownerId'] ?? 
                            chatRoomData['userId'] ?? 
                            chatRoomData['customerUid'];
          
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
              otherUserId: workerId,
              otherUserName: workerName,
              otherUserProfilePic: profilePic,
            ),
          ),
        );
      },
      onLongPress: () {
        _showDeleteDialog(context, chatRoomId, workerName);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.grey.withValues(alpha: 0.1),
            width: 0.5,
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
            _buildProfileImage(profilePic, avatarColor,
                name: workerName, isOnline: isOnline),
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
                          workerName,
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
                            fontWeight:
                                hasUnread ? FontWeight.w700 : FontWeight.normal,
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
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: profilePic != null && profilePic.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: CachedNetworkImage(
                    imageUrl: profilePic,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) {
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
      child: SingleChildScrollView(
        // Wrap in SingleChildScrollView to handle potential overflow
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          constraints:
              const BoxConstraints(maxWidth: 320), // Add max width constraint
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
            mainAxisSize:
                MainAxisSize.min, // Ensure column takes minimum space needed
            children: [
              Lottie.asset(
                'assets/lottie/Chat Bubble.json',
                width: 200,
                height: 200,
                fit: BoxFit.contain,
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
              const SizedBox(height: 50), // Reduced spacing // Reduced spacing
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

  // Calculate offline duration for Skilled Workers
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
  void _showDeleteDialog(
      BuildContext context, String chatRoomId, String workerName) {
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
                'Are you sure you want to delete your conversation with $workerName?',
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

  // Delete conversation (Soft Delete)
  Future<void> _deleteConversation(String chatRoomId) async {
    try {
      // Get current state of the chat room
      final docRef = _firestore.collection('chat_rooms').doc(chatRoomId);
      final docSnap = await docRef.get();

      if (!docSnap.exists) return;

      final data = docSnap.data() as Map<String, dynamic>;
      final bool deletedByWorker = data['deletedByWorker'] ?? false;

      if (deletedByWorker) {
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
        // Only homeowner deleting, perform soft delete
        await docRef.update({
          'deletedByHomeowner': true,
        });
        debugPrint('Soft deleted conversation for homeowner');
      }

      // Clear cache to ensure UI updates
      try {
        await _cacheService.clearChatRoomsCache();
      } catch (e) {
        debugPrint('Error clearing cache: $e');
      }

      Fluttertoast.showToast(
        msg: 'Conversation removed',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );
    } catch (e) {
      debugPrint('Error deleting conversation: $e');

      Fluttertoast.showToast(
        msg: 'Failed to remove conversation: ${e.toString()}',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }
}
