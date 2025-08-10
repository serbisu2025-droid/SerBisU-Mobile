import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import '../chat/real_time_chat_screen.dart';

class SPMessagesScreen extends StatefulWidget {
  const SPMessagesScreen({super.key});

  @override
  State<SPMessagesScreen> createState() => _SPMessagesScreenState();
}

class _SPMessagesScreenState extends State<SPMessagesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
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
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: Text(
          'Messages',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
            fontSize: 22,
          ),
        ),
      ),
      body: Column(
        children: [
          // Contact section with white background
          Container(
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 12, bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.people, size: 18, color: secondaryColor),
                      const SizedBox(width: 6),
                      Text(
                        'Recent Contacts',
                        style: GoogleFonts.poppins(
                          color: secondaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildRecentContactsStream(),
              ],
            ),
          ),
          // Separator
          Container(
            height: 4,
            color: Colors.grey[100],
          ),
          // All messages header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: lightAccentColor,
            child: Row(
              children: [
                Icon(Icons.chat_outlined, size: 18, color: primaryColor),
                const SizedBox(width: 8),
                Text(
                  'All Conversations',
                  style: GoogleFonts.poppins(
                    color: primaryColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: secondaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection('chat_rooms')
                        .where('providerId', isEqualTo: currentUser.uid)
                        .snapshots(),
                    builder: (context, snapshot) {
                      final count = snapshot.data?.docs.length ?? 0;
                      return Text(
                        '$count',
                        style: GoogleFonts.poppins(
                          color: secondaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('chat_rooms')
                  .where('providerId', isEqualTo: currentUser.uid)
                  .orderBy('lastMessageTime', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildLoadingShimmer();
                }

                final chatRooms = snapshot.data?.docs ?? [];

                if (chatRooms.isEmpty) {
                  return _buildEmptyState();
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    // Force refresh
                    setState(() {});
                  },
                  color: primaryColor,
                  child: ListView.builder(
                    itemCount: chatRooms.length,
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (context, index) {
                      final chatRoom = chatRooms[index].data() as Map<String, dynamic>;
                      final jobId = chatRoom['jobId'];
                      final customerId = chatRoom['customerId'];
                      final lastMessage = chatRoom['lastMessage'] ?? 'No messages yet';
                      final lastMessageTime = chatRoom['lastMessageTime'] != null 
                          ? (chatRoom['lastMessageTime'] as Timestamp).toDate()
                          : DateTime.now();
                      final customerName = chatRoom['customerName'] ?? 'Unknown Customer';
                      final hasUnread = chatRoom['unreadProviderMessages'] != null && 
                          (chatRoom['unreadProviderMessages'] as num) > 0;
                      
                      return FutureBuilder<DocumentSnapshot>(
                        future: _firestore.collection('homeowners').doc(customerId).get(),
                        builder: (context, customerSnapshot) {
                          String profileImageUrl = '';
                          if (customerSnapshot.hasData && customerSnapshot.data!.exists) {
                            final customerData = customerSnapshot.data!.data() as Map<String, dynamic>;
                            profileImageUrl = customerData['profileImageUrl'] ?? customerData['profileImage'] ?? '';
                          }

                          return _buildMessageCard(
                            context: context,
                            chatRoomId: chatRooms[index].id,
                            customerName: customerName,
                            jobId: jobId,
                            customerId: customerId,
                            lastMessage: lastMessage,
                            lastMessageTime: lastMessageTime,
                            profilePic: profileImageUrl,
                            hasUnread: hasUnread,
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
    );
  }

  Widget _buildRecentContactsStream() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('chat_rooms')
          .where('providerId', isEqualTo: _auth.currentUser?.uid)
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
          height: 100,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: chatRooms.length,
            itemBuilder: (context, index) {
              final chatRoom = chatRooms[index].data() as Map<String, dynamic>;
              final customerId = chatRoom['customerId'];
              final customerName = chatRoom['customerName'] ?? 'Unknown';
              final hasUnread = chatRoom['unreadProviderMessages'] != null && 
                  (chatRoom['unreadProviderMessages'] as num) > 0;
              final chatRoomId = chatRooms[index].id;
              final jobId = chatRoom['jobId'];

              return FutureBuilder<DocumentSnapshot>(
                future: _firestore.collection('homeowners').doc(customerId).get(),
                builder: (context, customerSnapshot) {
                  String profileImageUrl = '';
                  if (customerSnapshot.hasData && customerSnapshot.data!.exists) {
                    final customerData = customerSnapshot.data!.data() as Map<String, dynamic>;
                    profileImageUrl = customerData['profileImageUrl'] ?? customerData['profileImage'] ?? '';
                  }

                  return GestureDetector(
                    onTap: () {
                      if (hasUnread) {
                        _firestore
                            .collection('chat_rooms')
                            .doc(chatRoomId)
                            .update({'unreadProviderMessages': 0});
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
                      index: index,
                    ),
                  );
                }
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildContactsLoadingShimmer() {
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (context, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              width: 60,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 12,
                    width: 40,
                    color: Colors.white,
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
    
    return Container(
      width: 60,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: hasUnread ? warningColor : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: imageUrl != null && imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => CircleAvatar(
                          backgroundColor: avatarColor,
                          child: Icon(Icons.person, color: primaryColor),
                        ),
                      )
                    : CircleAvatar(
                        backgroundColor: avatarColor,
                        child: Icon(Icons.person, color: primaryColor),
                      ),
                ),
              ),
              if (hasUnread)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: warningColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            name.split(' ').first,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w500,
              color: hasUnread ? warningColor : primaryColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
  
  Widget _buildMessageCard({
    required BuildContext context,
    required String chatRoomId,
    required String customerName,
    required String jobId,
    required String customerId,
    required String lastMessage, 
    required DateTime lastMessageTime,
    String? profilePic,
    bool hasUnread = false,
    int index = 0,
  }) {
    // Alternate subtle background colors for cards
    final isEven = index % 2 == 0;
    final cardBaseColor = isEven ? Colors.white : lightAccentColor;
    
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
          color: Colors.red,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete,
          color: Colors.white,
        ),
      ),
      confirmDismiss: (direction) async {
        return await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(
                'Delete Chat',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                ),
              ),
              content: Text(
                'Are you sure you want to delete this chat?',
                style: GoogleFonts.poppins(),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    'Delete',
                    style: GoogleFonts.poppins(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
      onDismissed: (direction) async {
        final currentContext = context;
        
        try {
          // Delete messages in the chat room
          final messages = await _firestore
              .collection('chat_rooms')
              .doc(chatRoomId)
              .collection('messages')
              .get();
          
          for (var message in messages.docs) {
            await message.reference.delete();
          }

          // Delete the chat room
          await _firestore
              .collection('chat_rooms')
              .doc(chatRoomId)
              .delete();

          if (mounted && currentContext.mounted) {
            ScaffoldMessenger.of(currentContext).showSnackBar(
              SnackBar(
                content: Text(
                  'Chat deleted',
                  style: GoogleFonts.poppins(),
                ),
                backgroundColor: Colors.green,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                margin: const EdgeInsets.all(10),
              ),
            );
          }
        } catch (e) {
          if (mounted && currentContext.mounted) {
            ScaffoldMessenger.of(currentContext).showSnackBar(
              SnackBar(
                content: Text(
                  'Error deleting chat',
                  style: GoogleFonts.poppins(),
                ),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                margin: const EdgeInsets.all(10),
              ),
            );
          }
        }
      },
      child: GestureDetector(
        onTap: () {
          // When opening the chat, mark unread as read
          if (hasUnread) {
            _firestore
                .collection('chat_rooms')
                .doc(chatRoomId)
                .update({'unreadProviderMessages': 0});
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
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: hasUnread ? accentColor.withValues(alpha: 0.3) : cardBaseColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
            border: hasUnread 
              ? Border.all(color: warningColor.withValues(alpha: 0.5), width: 1.5)
              : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _buildProfileImage(profilePic, avatarColor),
              const SizedBox(width: 12),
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
                              fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w500,
                              fontSize: 16,
                              color: hasUnread ? warningColor : primaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: hasUnread 
                              ? warningColor.withValues(alpha: 0.15) 
                              : lightAccentColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _formatTime(lastMessageTime),
                            style: GoogleFonts.poppins(
                              color: hasUnread ? warningColor : secondaryColor,
                              fontSize: 10,
                              fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lastMessage,
                            style: GoogleFonts.poppins(
                              color: hasUnread ? primaryColor.withValues(alpha: 0.8) : Colors.grey[600],
                              fontSize: 14,
                              fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasUnread)
                          Container(
                            margin: const EdgeInsets.only(left: 4),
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
      ),
    );
  }
  
  Widget _buildProfileImage(String? profilePic, Color avatarColor) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: avatarColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: profilePic != null && profilePic.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Image.network(
                profilePic,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Icon(
                      Icons.person,
                      color: primaryColor,
                      size: 24,
                    ),
                  );
                },
              ),
            )
          : Center(
              child: Icon(
                Icons.person,
                color: primaryColor,
                size: 24,
              ),
            ),
    );
  }
  
  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 48,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Messages Yet',
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your conversations with customers will appear here',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
          ],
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
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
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
                                  height: 18,
                                  color: Colors.white,
                                  margin: const EdgeInsets.only(bottom: 8, right: 8),
                                ),
                              ),
                              Container(
                                width: 40,
                                height: 12,
                                color: Colors.white,
                              ),
                            ],
                          ),
                          Container(
                            width: double.infinity,
                            height: 14,
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
}
