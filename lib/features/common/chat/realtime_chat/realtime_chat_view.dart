import 'dart:math' show pi, sin;
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
// Added for jsonEncode/Decode // Added for SharedPreferences

class RealTimeChatScreen extends StatefulWidget {
  final String chatRoomId;
  final String jobId;
  final String otherUserId;
  final String otherUserName;
  final String? otherUserProfilePic;

  const RealTimeChatScreen({
    super.key,
    required this.chatRoomId,
    required this.jobId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserProfilePic,
  });

  @override
  State<RealTimeChatScreen> createState() => _RealTimeChatScreenState();
}

class _RealTimeChatScreenState extends State<RealTimeChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  bool _isTyping = false;
  bool _isUploading = false;
  Timer? _typingTimer;
  StreamSubscription? _typingSubscription;
  StreamSubscription<QuerySnapshot>? _messageSubscription;

  // Add variables to store booking information
  String? _bookingId;
  String? _serviceName;
  String? _price;

  @override
  void initState() {
    super.initState();
    _markMessagesAsRead();
    _listenForTypingIndicator();
    _setupMessageListener();
    _loadBookingInfo();

    // Add text change listener to detect typing
    _messageController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChanged);
    _typingTimer?.cancel();
    _typingSubscription?.cancel();
    _messageSubscription?.cancel();

    // Clear typing status when leaving chat
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'typingUsers': FieldValue.arrayRemove([currentUser.uid])
      });
    }

    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Load booking information from chat room
  Future<void> _loadBookingInfo() async {
    try {
      final chatRoomDoc = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .get();

      if (chatRoomDoc.exists && mounted) {
        final data = chatRoomDoc.data() as Map<String, dynamic>;
        debugPrint('Chat room data: ${data.keys.join(', ')}');
        debugPrint('bookingId: ${data['bookingId']}');
        debugPrint('jobId: ${data['jobId']}');
        debugPrint('serviceName: ${data['serviceName']}');

        String? bookingId = data['bookingId'];
        String? serviceName = data['serviceName'];

        // Always try to fetch from booking document to get the most updated info (like price)
        final jobId = data['jobId'];
        if (jobId != null) {
          debugPrint('Fetching info from booking document: $jobId');
          final bookingDoc =
              await _firestore.collection('bookings').doc(jobId).get();

          if (bookingDoc.exists) {
            final bookingData = bookingDoc.data() as Map<String, dynamic>;
            bookingId = bookingData['referenceNumber'] ?? bookingId;
            serviceName = bookingData['jobType'] ?? serviceName;

            // Handle price being double or string
            final dynamic priceData = bookingData['price'];
            if (priceData != null) {
              _price = priceData.toString();
            }

            debugPrint('Reference number from booking: $bookingId');
            debugPrint('Service name from booking: $serviceName');
            debugPrint('Price from booking: $_price');
          }
        }

        // Fallback to chat room data if booking doc didn't have it
        if (_price == null && data['price'] != null) {
          _price = data['price'].toString();
        }

        setState(() {
          _bookingId = bookingId;
          _serviceName = serviceName;
        });
      }
    } catch (e) {
      debugPrint('Error loading booking info: $e');
    }
  }

  void _onTextChanged() {
    final currentUser = _auth.currentUser;
    if (currentUser == null || !mounted) return;

    if (_messageController.text.trim().isNotEmpty) {
      // Update typing status in Firestore
      _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'typingUsers': FieldValue.arrayUnion([currentUser.uid])
      });

      // Reset timer if typing
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          // Remove user from typing list after delay
          _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
            'typingUsers': FieldValue.arrayRemove([currentUser.uid])
          });
        }
      });
    } else {
      // If text is empty, immediately remove from typing users
      _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'typingUsers': FieldValue.arrayRemove([currentUser.uid])
      });
      _typingTimer?.cancel();
    }
  }

  void _listenForTypingIndicator() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    _typingSubscription = _firestore
        .collection('chat_rooms')
        .doc(widget.chatRoomId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && mounted) {
        final data = snapshot.data() as Map<String, dynamic>;
        final typingUsers = List<String>.from(data['typingUsers'] ?? []);

        // Check if the other user is typing (exclude current user)
        final isOtherUserTyping = typingUsers.contains(widget.otherUserId) &&
            !typingUsers.contains(currentUser.uid);

        if (isOtherUserTyping != _isTyping) {
          setState(() {
            _isTyping = isOtherUserTyping;
          });
        }
      } else if (mounted) {
        // If snapshot doesn't exist, ensure typing is false
        if (_isTyping) {
          setState(() {
            _isTyping = false;
          });
        }
      }
    });
  }

  void _setupMessageListener() {
    _messageSubscription = _firestore
        .collection('chat_rooms')
        .doc(widget.chatRoomId)
        .collection('messages')
        .where('senderId', isEqualTo: widget.otherUserId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      if (mounted && snapshot.docs.isNotEmpty) {
        _markMessagesAsRead();
      }
    });
  }

  Future<void> _markMessagesAsRead() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    try {
      // Get unread messages from the other user
      final messagesSnapshot = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
          .where('senderId', isEqualTo: widget.otherUserId)
          .where('isRead', isEqualTo: false)
          .get();

      // Find unread messages from the other user and update them
      final batch = _firestore.batch();
      int updateCount = 0;

      for (var doc in messagesSnapshot.docs) {
        final data = doc.data();
        // Only mark messages from the other user that are unread
        if (data['senderId'] != currentUser.uid && data['isRead'] == false) {
          batch.update(doc.reference, {'isRead': true});
          updateCount++;
        }

        // Limit batch size to avoid hitting Firestore limits
        if (updateCount >= 500) {
          await batch.commit();
          updateCount = 0;
        }
      }

      // Commit any remaining updates
      if (updateCount > 0) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    }

    // Reset the unread counter for the current user in the chat room document
    try {
      final chatRoomDoc = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .get();
      
      if (chatRoomDoc.exists) {
        final data = chatRoomDoc.data();
        if (data != null) {
          String? unreadField;
          final customerId = data['customerId'] ?? 
                            data['homeownerId'] ?? 
                            data['userId'] ?? 
                            data['customerUid'];
          
          if (currentUser.uid == customerId) {
            unreadField = 'unreadCustomerMessages';
          } else if (currentUser.uid == data['workerId']) {
            unreadField = 'unreadWorkerMessages';
          }

          if (unreadField != null && (data[unreadField] ?? 0) > 0) {
            await _firestore
                .collection('chat_rooms')
                .doc(widget.chatRoomId)
                .update({unreadField: 0});
            debugPrint('Reset $unreadField to 0');
          }
        }
      }
    } catch (e) {
      debugPrint('Error resetting unread counter: $e');
    }

    // Make sure the chat room has a typingUsers array field
    try {
      final chatRoomDoc = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .get();

      if (chatRoomDoc.exists) {
        final data = chatRoomDoc.data();
        if (data != null && !data.containsKey('typingUsers')) {
          await _firestore
              .collection('chat_rooms')
              .doc(widget.chatRoomId)
              .update({'typingUsers': []});
        }
      }
    } catch (e) {
      debugPrint('Error updating typingUsers field: $e');
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final message = _messageController.text.trim();
    _messageController.clear();

    // Clear typing status when sending message
    _typingTimer?.cancel();
    await _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
      'typingUsers': FieldValue.arrayRemove([currentUser.uid])
    });

    // Add message to chat room
    await _firestore
        .collection('chat_rooms')
        .doc(widget.chatRoomId)
        .collection('messages')
        .add({
      'text': message,
      'senderId': currentUser.uid,
      'receiverId': widget.otherUserId,
      'timestamp': FieldValue.serverTimestamp(),
      'isRead': false,
    });

    // Update chat room's last message and increment unread counter for recipient
    final chatRoomDoc =
        await _firestore.collection('chat_rooms').doc(widget.chatRoomId).get();
    final chatRoomData = chatRoomDoc.data();

    String unreadField = '';
    if (chatRoomData != null) {
      final customerId = chatRoomData['customerId'] ?? 
                        chatRoomData['homeownerId'] ?? 
                        chatRoomData['userId'] ?? 
                        chatRoomData['customerUid'];
      
      if (currentUser.uid == customerId) {
        unreadField = 'unreadWorkerMessages';
      } else if (currentUser.uid == chatRoomData['workerId']) {
        unreadField = 'unreadCustomerMessages';
      }
    }

    await _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
      'lastMessage': message,
      'lastMessageTime': FieldValue.serverTimestamp(),
      'deletedByHomeowner': false, // Reset unhide for homeowner
      'deletedByWorker': false,    // Reset unhide for worker
      if (unreadField.isNotEmpty) unreadField: FieldValue.increment(1),
    });
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );

      if (image == null) return;

      setState(() => _isUploading = true);

      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final String fileName = const Uuid().v4();
      final Reference ref = _storage.ref().child('chat_images/$fileName.jpg');

      await ref.putFile(File(image.path));
      final String imageUrl = await ref.getDownloadURL();

      // Add image message to chat room
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
          .add({
        'imageUrl': imageUrl,
        'senderId': currentUser.uid,
        'receiverId': widget.otherUserId,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'type': 'image',
      });

      // Update chat room's last message and increment unread counter for recipient
      final chatRoomDoc = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .get();
      final chatRoomData = chatRoomDoc.data();

      String unreadField = '';
      if (chatRoomData != null) {
        final customerId = chatRoomData['customerId'] ?? 
                          chatRoomData['homeownerId'] ?? 
                          chatRoomData['userId'] ?? 
                          chatRoomData['customerUid'];
        
        if (currentUser.uid == customerId) {
          unreadField = 'unreadWorkerMessages';
        } else if (currentUser.uid == chatRoomData['workerId']) {
          unreadField = 'unreadCustomerMessages';
        }
      }

      await _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'lastMessage': '📷 Image',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'deletedByHomeowner': false, // Reset unhide for homeowner
        'deletedByWorker': false,    // Reset unhide for worker
        if (unreadField.isNotEmpty) unreadField: FieldValue.increment(1),
      });

      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image uploaded successfully')),
        );
      }
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to upload image')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please sign in to chat')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF003B73).withValues(alpha: 0.1),
              backgroundImage: widget.otherUserProfilePic != null &&
                      widget.otherUserProfilePic!.isNotEmpty
                  ? NetworkImage(widget.otherUserProfilePic!)
                  : null,
              child: (widget.otherUserProfilePic == null ||
                      widget.otherUserProfilePic!.isEmpty)
                  ? const Icon(
                      Icons.person,
                      color: Color(0xFF003B73),
                      size: 18,
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.otherUserName,
                    style: GoogleFonts.poppins(
                      color: Colors.black87,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  StreamBuilder<DocumentSnapshot>(
                    stream: _firestore
                        .collection('chat_rooms')
                        .doc(widget.chatRoomId)
                        .snapshots(),
                    builder: (context, roomSnapshot) {
                      String collectionPath = 'skilled_workers';
                      if (roomSnapshot.hasData && roomSnapshot.data!.exists) {
                        final roomData =
                            roomSnapshot.data!.data() as Map<String, dynamic>;
                        if (widget.otherUserId == roomData['customerId']) {
                          collectionPath = 'homeowners';
                        }
                      }

                      return StreamBuilder<DocumentSnapshot>(
                        stream: _firestore
                            .collection(collectionPath)
                            .doc(widget.otherUserId)
                            .snapshots(),
                        builder: (context, userSnapshot) {
                          bool isOnline = false;
                          if (userSnapshot.hasData &&
                              userSnapshot.data!.exists) {
                            final userData = userSnapshot.data!.data()
                                as Map<String, dynamic>;
                            isOnline = userData['isOnline'] ?? false;
                          }
                          return Text(
                            isOnline ? 'Active now' : 'Offline',
                            style: GoogleFonts.poppins(
                              color: isOnline ? Colors.green : Colors.grey,
                              fontSize: 11,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Light divider
            Container(
              height: 1,
              color: Colors.grey[200],
            ),
            // Display booking information if available
            if (_bookingId != null || _serviceName != null) ...[
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF003B73).withValues(alpha: 0.05),
                      const Color(0xFF003B73).withValues(alpha: 0.02),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF003B73).withValues(alpha: 0.2),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF003B73).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            size: 16,
                            color: Color(0xFF003B73),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Order Details',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF003B73),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_bookingId != null) ...[
                      Row(
                        children: [
                          Text(
                            'Order ID: ',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _bookingId!,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ).copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (_serviceName != null) ...[
                      Row(
                        children: [
                          Text(
                            'Service: ',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _serviceName!,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (_price != null) ...[
                      Row(
                        children: [
                          Text(
                            'Price: ',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _price!,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('chat_rooms')
                    .doc(widget.chatRoomId)
                    .collection('messages')
                    .orderBy('timestamp', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }

                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = snapshot.data?.docs ?? [];

                  if (messages.isEmpty) {
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73)
                                    .withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 48,
                                color: Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'No messages yet',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Start the conversation',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message =
                          messages[index].data() as Map<String, dynamic>;
                      final messageId = messages[index].id;
                      final isMe = message['senderId'] == currentUser.uid;
                      final text = message['text'] as String?;
                      final imageUrl = message['imageUrl'] as String?;
                      final timestamp = message['timestamp'] != null
                          ? (message['timestamp'] as Timestamp).toDate()
                          : DateTime.now();

                      // Get previous and next message to group bubbles
                      final isPreviousSameSender =
                          index < messages.length - 1 &&
                              (messages[index + 1].data()
                                      as Map<String, dynamic>)['senderId'] ==
                                  message['senderId'];
                      final isNextSameSender = index > 0 &&
                          (messages[index - 1].data()
                                  as Map<String, dynamic>)['senderId'] ==
                              message['senderId'];

                      return ChatMessage(
                        text: text,
                        imageUrl: imageUrl,
                        isUser: isMe,
                        timestamp: timestamp,
                        profilePic: isMe ? null : widget.otherUserProfilePic,
                        onLongPress: isMe
                            ? () => _showDeleteDialog(
                                context, messageId, imageUrl, null)
                            : null,
                        isFirstInGroup: !isPreviousSameSender,
                        isLastInGroup: !isNextSameSender,
                      );
                    },
                  );
                },
              ),
            ),
            if (_isTyping)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                alignment: Alignment.centerLeft,
                child: const Row(
                  children: [
                    TypingIndicator(),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(5),
                    blurRadius: 4,
                    offset: const Offset(0, -1),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFF003B73),
                      size: 22,
                    ),
                    onPressed: _pickAndUploadImage,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _messageController,
                        decoration: InputDecoration(
                          hintText: 'Message...',
                          hintStyle: GoogleFonts.poppins(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _messageController,
                    builder: (context, value, child) {
                      final hasText = value.text.trim().isNotEmpty;
                      return GestureDetector(
                        onTap: hasText ? _sendMessage : null,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: hasText ? Colors.blue : Colors.grey[200],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.send,
                            color: hasText ? Colors.white : Colors.grey,
                            size: 20,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            if (_isUploading)
              Container(
                padding: const EdgeInsets.all(8),
                child: const LinearProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Add a method to show delete confirmation dialog
  Future<void> _showDeleteDialog(BuildContext context, String messageId,
      String? imageUrl, String? audioUrl) async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete Message?',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'This message will be permanently deleted.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
              ),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          TextButton(
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                color: Colors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              _deleteMessage(messageId, imageUrl, audioUrl);
            },
          ),
        ],
      ),
    );
  }

  // Add a method to delete messages and media
  Future<void> _deleteMessage(
      String messageId, String? imageUrl, String? audioUrl) async {
    try {
      // Show a loading indicator
      setState(() => _isUploading = true);

      // Delete from Firestore
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
          .doc(messageId)
          .delete();

      // Delete image from Firebase Storage if exists
      if (imageUrl != null) {
        try {
          final ref = FirebaseStorage.instance.refFromURL(imageUrl);
          await ref.delete();
        } catch (e) {
          // Continue even if image deletion fails
        }
      }

      // Update lastMessage in chat room if this was the last message
      await _updateLastMessageAfterDelete();

      // Hide loading indicator
      setState(() => _isUploading = false);

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message deleted'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // Hide loading indicator
      setState(() => _isUploading = false);

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete message: $e'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  // Update last message in chat room after a message is deleted
  Future<void> _updateLastMessageAfterDelete() async {
    try {
      // Get the most recent message
      final messagesSnapshot = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();

      // If there are no messages left
      if (messagesSnapshot.docs.isEmpty) {
        await _firestore
            .collection('chat_rooms')
            .doc(widget.chatRoomId)
            .update({
          'lastMessage': 'No messages',
          'lastMessageTime': FieldValue.serverTimestamp(),
        });
        return;
      }

      // Get the most recent message data
      final lastMessage = messagesSnapshot.docs.first.data();
      String messageText = 'Message';

      // Determine message type
      if (lastMessage['text'] != null) {
        messageText = lastMessage['text'];
      } else if (lastMessage['imageUrl'] != null) {
        messageText = '📷 Image';
      }

      // Update the chat room with the new last message
      await _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'lastMessage': messageText,
        'lastMessageTime': lastMessage['timestamp'],
      });
    } catch (e) {
      // Don't show error to user, this is a background operation
    }
  }
}

class ChatMessage extends StatefulWidget {
  final String? text;
  final String? imageUrl;
  final bool isUser;
  final DateTime timestamp;
  final String? profilePic;
  final VoidCallback? onLongPress;
  final bool isFirstInGroup;
  final bool isLastInGroup;

  const ChatMessage({
    super.key,
    this.text,
    this.imageUrl,
    required this.isUser,
    required this.timestamp,
    this.profilePic,
    this.onLongPress,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
  });

  @override
  State<ChatMessage> createState() => _ChatMessageState();
}

class _ChatMessageState extends State<ChatMessage> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      // Add less padding when messages are grouped
      padding: EdgeInsets.only(
        bottom: widget.isLastInGroup ? 12 : 2,
        top: widget.isFirstInGroup ? 8 : 2,
      ),
      child: Row(
        mainAxisAlignment:
            widget.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!widget.isUser && widget.isFirstInGroup) ...[
            CircleAvatar(
              backgroundColor: const Color(0xFF003B73).withValues(alpha: 0.1),
              backgroundImage:
                  widget.profilePic != null && widget.profilePic!.isNotEmpty
                      ? NetworkImage(widget.profilePic!)
                      : null,
              radius: 12,
              child: (widget.profilePic == null || widget.profilePic!.isEmpty)
                  ? const Icon(
                      Icons.person,
                      color: Color(0xFF003B73),
                      size: 12,
                    )
                  : null,
            ),
            const SizedBox(width: 8),
          ] else if (!widget.isUser) ...[
            // Space holder for alignment when no avatar is shown
            const SizedBox(width: 32),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: widget.isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                // Show timestamp for first message in group
                if (widget.isFirstInGroup && !widget.isUser)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      _formatTime(widget.timestamp),
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 10,
                      ),
                    ),
                  ),

                _buildMessageContent(),

                // Show timestamp for last message in group
                if (widget.isLastInGroup && widget.isUser)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, top: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(widget.timestamp),
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (widget.isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildMessageContent() {
    // Define bubble border radius based on grouping
    final BorderRadius borderRadius = widget.isUser
        ? BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: Radius.circular(widget.isFirstInGroup ? 18 : 5),
            bottomLeft: const Radius.circular(18),
            bottomRight: Radius.circular(widget.isLastInGroup ? 18 : 5),
          )
        : BorderRadius.only(
            topLeft: Radius.circular(widget.isFirstInGroup ? 18 : 5),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(widget.isLastInGroup ? 18 : 5),
            bottomRight: const Radius.circular(18),
          );

    // Set content based on message type
    Widget content;

    if (widget.imageUrl != null) {
      content = _buildImageContent(borderRadius);
    } else {
      content = _buildTextContent(borderRadius);
    }

    return content;
  }

  Widget _buildTextContent(BorderRadius borderRadius) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onLongPress: widget.isUser ? widget.onLongPress : null,
        borderRadius: borderRadius,
        child: Ink(
          decoration: BoxDecoration(
            color: widget.isUser ? const Color(0xFF003B73) : Colors.grey[100],
            borderRadius: borderRadius,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: screenWidth * 0.65,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              widget.text!,
              style: TextStyle(
                color: widget.isUser ? Colors.white : Colors.black87,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageContent(BorderRadius borderRadius) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: Colors.transparent,
            child: Image.network(
              widget.imageUrl!,
              fit: BoxFit.contain,
            ),
          ),
        );
      },
      onLongPress: widget.isUser ? widget.onLongPress : null,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        width: 200,
        height: 200,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Image.network(
            widget.imageUrl!,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                color: Colors.grey[200],
                child: Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                        : null,
                    strokeWidth: 2,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}

class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final double offset = (index * 0.3);
              return Container(
                padding: const EdgeInsets.all(3),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                child: Transform.translate(
                  offset: Offset(
                    0,
                    sin((_controller.value * 2 * pi) + offset) * 3,
                  ),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.grey[500],
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            },
          );
        }),
      ),
    );
  }
}
