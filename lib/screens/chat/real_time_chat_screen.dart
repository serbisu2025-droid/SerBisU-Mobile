import 'dart:math' show pi, sin, Random;
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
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
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  bool _isTyping = false;
  bool _isUploading = false;
  bool _isRecording = false;
  String? _recordingPath;
  Timer? _typingTimer;
  StreamSubscription? _typingSubscription;
  bool _audioRecorderInitialized = false;
  
  // Added for recording animation and UI
  int _recordingDuration = 0;
  Timer? _recordingTimer;
  // ValueNotifier for recording duration to reduce UI rebuilds
  final ValueNotifier<int> _recordingDurationNotifier = ValueNotifier<int>(0);
  // Add a ValueNotifier for audio levels to reduce UI rebuilds
  final ValueNotifier<List<double>> _audioLevelsNotifier = ValueNotifier<List<double>>(List.filled(30, 0.0));

  @override
  void initState() {
    super.initState();
    // Initialize recorder as soon as possible
    Future.delayed(Duration.zero, () {
      if (mounted) {
        _initializeAudioRecorder();
      }
    });
    _markMessagesAsRead();
    _listenForTypingIndicator();
    
    // Add text change listener to detect typing
    _messageController.addListener(_onTextChanged);
  }

  Future<void> _initializeAudioRecorder() async {
    if (!mounted) return;
    
    try {
      // Check permissions first
      bool hasPermission = await _audioRecorder.hasPermission();
      // We'll just store the permission status
      if (mounted) {
        setState(() {
          _audioRecorderInitialized = hasPermission;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _audioRecorderInitialized = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChanged);
    _typingTimer?.cancel();
    _typingSubscription?.cancel();
    
    // Clear typing status when leaving chat
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      _firestore.collection('chat_rooms').doc(widget.chatRoomId).update({
        'typingUsers': FieldValue.arrayRemove([currentUser.uid])
      });
    }
    
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _recordingDurationNotifier.dispose();
    _audioLevelsNotifier.dispose();
    super.dispose();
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

  Future<void> _markMessagesAsRead() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    try {
      // Get all messages in the chat room
      final messagesSnapshot = await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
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

    // Update chat room's last message
    await _firestore
        .collection('chat_rooms')
        .doc(widget.chatRoomId)
        .update({
          'lastMessage': message,
          'lastMessageTime': FieldValue.serverTimestamp(),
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

      // Update chat room's last message
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .update({
            'lastMessage': '📷 Image',
            'lastMessageTime': FieldValue.serverTimestamp(),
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

  Future<void> _startRecording() async {
    if (!_audioRecorderInitialized) {
      await _initializeAudioRecorder();
      if (!_audioRecorderInitialized) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cannot start recording. Microphone not available.'),
            ),
          );
        }
        return;
      }
    }
    
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (hasPermission) {
        // Get temp directory
        final tempDir = await getTemporaryDirectory();
        _recordingPath = '${tempDir.path}/${const Uuid().v4()}.m4a';
        
        // Configure recording
        await _audioRecorder.start(
          RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: _recordingPath!,
        );
        
        // Initialize values
        _recordingDuration = 0;
        _recordingDurationNotifier.value = 0;
        _audioLevelsNotifier.value = List.filled(30, 0.0);
        
        setState(() {
          _isRecording = true;
        });
        
        // Start a timer to update recording duration
        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          _recordingDuration++;
          _recordingDurationNotifier.value = _recordingDuration;
        });
        
        // Start listening to amplitude
        _startAmplitudeListening();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission not granted')),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isRecording = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error starting recording: $e')),
        );
      }
    }
  }
  
  void _startAmplitudeListening() {
    // Reduce the amplitude update frequency to reduce stuttering
    Timer.periodic(const Duration(milliseconds: 200), (timer) async {
      if (!_isRecording || !mounted) {
        timer.cancel();
        return;
      }
      
      try {
        final amp = await _audioRecorder.getAmplitude();
        if (_isRecording && mounted) {
          // Create a new copy of the audio levels
          final newLevels = List<double>.from(_audioLevelsNotifier.value);
          
          // Only update every third bar to reduce CPU load
          for (int i = 0; i < newLevels.length - 3; i += 3) {
            newLevels[i] = newLevels[i + 3];
            
            // Generate random values for neighboring bars instead of shifting
            if (i + 1 < newLevels.length) {
              newLevels[i + 1] = 0.1 + (Random().nextDouble() * 0.6);
            }
            if (i + 2 < newLevels.length) {
              newLevels[i + 2] = 0.1 + (Random().nextDouble() * 0.6);
            }
          }
          
          // Add new amplitude value
          double normalized = 0.1 + (amp.current + 60) / 60;
          normalized = normalized.clamp(0.1, 1.0);
          newLevels[newLevels.length - 1] = normalized;
          
          // Update the notifier instead of using setState
          _audioLevelsNotifier.value = newLevels;
          
          // Also update _audioLevels so it stays in sync
        }
      } catch (e) {
        // Ignore errors during amplitude listening
      }
    });
  }
  
  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }
  
  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    
    if (!_isRecording || !_audioRecorderInitialized) {
      setState(() {
        _isRecording = false;
      });
      return; // Don't try to stop if not recording or recorder not initialized
    }
    
    try {
      final path = await _audioRecorder.stop();
      
      setState(() {
        _isRecording = false;
      });
      
      if (path != null) {
        _uploadVoiceMessage(path);
      }
    } catch (e) {
      setState(() {
        _isRecording = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error stopping recording: $e')),
        );
      }
    }
  }
  
  Future<void> _uploadVoiceMessage(String filePath) async {
    try {
      setState(() => _isUploading = true);

      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final String fileName = const Uuid().v4();
      final Reference ref = _storage.ref().child('chat_audio/$fileName.m4a');
      
      await ref.putFile(File(filePath));
      final String audioUrl = await ref.getDownloadURL();
      
      // Get audio file duration
      final audioDuration = await _getAudioDuration(filePath);
      
      // Add audio message to chat room
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .collection('messages')
          .add({
            'audioUrl': audioUrl,
            'audioDuration': audioDuration,
            'senderId': currentUser.uid,
            'receiverId': widget.otherUserId,
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': false,
            'type': 'audio',
          });

      // Update chat room's last message
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .update({
            'lastMessage': '🎤 Voice message',
            'lastMessageTime': FieldValue.serverTimestamp(),
          });

      setState(() => _isUploading = false);
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload voice message: $e')),
        );
      }
    }
  }
  
  Future<int> _getAudioDuration(String filePath) async {
    try {
      // Use AudioPlayer to get duration
      final player = AudioPlayer();
      await player.setSourceDeviceFile(filePath);
      final duration = await player.getDuration();
      await player.dispose();
      
      return duration?.inSeconds ?? 0;
    } catch (e) {
      return 0; // Return 0 if duration cannot be determined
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

    // Ensure audio recorder is initialized
    if (!_audioRecorderInitialized) {
      Future.microtask(() {
        if (mounted) {
          _initializeAudioRecorder();
        }
      });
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
              backgroundImage: widget.otherUserProfilePic != null && widget.otherUserProfilePic!.isNotEmpty
                  ? NetworkImage(widget.otherUserProfilePic!)
                  : null,
              child: (widget.otherUserProfilePic == null || widget.otherUserProfilePic!.isEmpty)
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
                        .collection(currentUser.uid == widget.otherUserId ? 'homeowners' : 'service_providers')
                        .doc(widget.otherUserId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      bool isOnline = false;
                      if (snapshot.hasData && snapshot.data!.exists) {
                        final userData = snapshot.data!.data() as Map<String, dynamic>;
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
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFF003B73).withValues(alpha: 0.1),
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
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index].data() as Map<String, dynamic>;
                      final messageId = messages[index].id;
                      final isMe = message['senderId'] == currentUser.uid;
                      final text = message['text'] as String?;
                      final imageUrl = message['imageUrl'] as String?;
                      final audioUrl = message['audioUrl'] as String?;
                      final audioDuration = message['audioDuration'] as int?;
                      final timestamp = message['timestamp'] != null 
                          ? (message['timestamp'] as Timestamp).toDate()
                          : DateTime.now();
                      
                      // Get previous and next message to group bubbles
                      final isPreviousSameSender = index < messages.length - 1 &&
                          (messages[index + 1].data() as Map<String, dynamic>)['senderId'] == message['senderId'];
                      final isNextSameSender = index > 0 &&
                          (messages[index - 1].data() as Map<String, dynamic>)['senderId'] == message['senderId'];

                      return ChatMessage(
                        text: text,
                        imageUrl: imageUrl,
                        audioUrl: audioUrl,
                        audioDuration: audioDuration,
                        isUser: isMe,
                        timestamp: timestamp,
                        profilePic: isMe ? null : widget.otherUserProfilePic,
                        onLongPress: isMe ? () => _showDeleteDialog(context, messageId, imageUrl, audioUrl) : null,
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    const TypingIndicator(),
                  ],
                ),
              ),
            if (_isRecording)
              // Use RepaintBoundary to isolate repainting for recording UI
              RepaintBoundary(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  color: Colors.grey[100],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.mic,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Recording...',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w500,
                                color: Colors.red,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            // Use ValueListenableBuilder for more efficient redraws
                            SizedBox(
                              height: 20,
                              child: RepaintBoundary(
                                child: ValueListenableBuilder<List<double>>(
                                  valueListenable: _audioLevelsNotifier,
                                  builder: (context, levels, _) {
                                    return CustomPaint(
                                      painter: AudioLevelsPainter(
                                        levels: levels,
                                        color: Colors.red,
                                      ),
                                      size: const Size(double.infinity, 20),
                                    );
                                  }
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Separate timer display to avoid rebuilding entire UI
                      ValueListenableBuilder<int>(
                        valueListenable: _recordingDurationNotifier,
                        builder: (context, duration, _) {
                          return Text(
                            _formatDuration(duration),
                            style: GoogleFonts.poppins(
                              color: Colors.red,
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: _stopRecording,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.stop,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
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
                    icon: Icon(
                      Icons.photo_library_outlined,
                      color: const Color(0xFF003B73),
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
                  GestureDetector(
                    onLongPress: () {
                      if (!_audioRecorderInitialized) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Microphone not available. Please check permissions'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                        return;
                      }
                      _startRecording();
                    },
                    onLongPressEnd: (_) {
                      if (_isRecording) {
                        _stopRecording();
                      }
                    },
                    onLongPressCancel: () {
                      if (_isRecording) {
                        _stopRecording();
                      }
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _isRecording ? Colors.red : Colors.grey[200],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isRecording ? Icons.stop : Icons.mic,
                        color: _isRecording 
                            ? Colors.white 
                            : const Color(0xFF003B73),
                        size: 20,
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
  Future<void> _showDeleteDialog(BuildContext context, String messageId, String? imageUrl, String? audioUrl) async {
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
  Future<void> _deleteMessage(String messageId, String? imageUrl, String? audioUrl) async {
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
      
      // Delete audio from Firebase Storage if exists
      if (audioUrl != null) {
        try {
          final ref = FirebaseStorage.instance.refFromURL(audioUrl);
          await ref.delete();
        } catch (e) {
          // Continue even if audio deletion fails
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
      } else if (lastMessage['audioUrl'] != null) {
        messageText = '🎤 Voice message';
      }
      
      // Update the chat room with the new last message
      await _firestore
          .collection('chat_rooms')
          .doc(widget.chatRoomId)
          .update({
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
  final String? audioUrl;
  final int? audioDuration;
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
    this.audioUrl,
    this.audioDuration,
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
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  // Added for limiting rebuild frequency during playback
  final List<double> _cachedWaveformHeights = [];
  
  @override
  void initState() {
    super.initState();
    
    if (widget.audioUrl != null) {
      _setupAudioPlayer();
      // Pre-generate waveform heights to reduce CPU usage
      _generateWaveformHeights();
    }
  }
  
  void _generateWaveformHeights() {
    final random = Random();
    _cachedWaveformHeights.clear();
    for (int i = 0; i < 20; i++) {
      _cachedWaveformHeights.add(4 + random.nextDouble() * 16);
    }
  }
  
  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }
  
  void _setupAudioPlayer() {
    // Set up audio duration
    if (widget.audioDuration != null) {
      _duration = Duration(seconds: widget.audioDuration!);
    }
    
    // Listen to audio position changes
    _audioPlayer.onPositionChanged.listen((position) {
      if (mounted) {
        setState(() {
          _position = position;
        });
      }
    });
    
    // Listen to audio player state changes
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }
  
  Future<void> _playPause() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(widget.audioUrl!));
    }
    
    setState(() {
      _isPlaying = !_isPlaying;
    });
  }
  
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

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
              backgroundImage: widget.profilePic != null && widget.profilePic!.isNotEmpty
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
              crossAxisAlignment:
                  widget.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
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
          if (widget.isUser)
            const SizedBox(width: 8),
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
    } else if (widget.audioUrl != null) {
      content = _buildAudioContent(borderRadius);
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
            color: widget.isUser 
                ? const Color(0xFF003B73) 
                : Colors.grey[100],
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
  
  Widget _buildAudioContent(BorderRadius borderRadius) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onLongPress: widget.isUser ? widget.onLongPress : null,
        borderRadius: borderRadius,
        child: Ink(
          decoration: BoxDecoration(
            color: widget.isUser 
                ? const Color(0xFF003B73) 
                : Colors.grey[100],
            borderRadius: borderRadius,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            width: 200,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _playPause,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: widget.isUser 
                              ? Colors.white.withAlpha(40)
                              : Colors.grey[300],
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isPlaying ? Icons.pause : Icons.play_arrow,
                          color: widget.isUser 
                              ? Colors.white
                              : Colors.black54,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _isPlaying 
                        ? SizedBox(
                            height: 20,
                            child: RepaintBoundary(
                              child: OptimizedSoundWaves(
                                key: ValueKey('${widget.audioUrl}-$_isPlaying'),
                                color: widget.isUser
                                    ? Colors.white
                                    : Colors.black54,
                                heights: _cachedWaveformHeights,
                              ),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LinearProgressIndicator(
                                value: _duration.inSeconds > 0
                                    ? _position.inSeconds / _duration.inSeconds
                                    : 0.0,
                                backgroundColor: widget.isUser
                                    ? Colors.white.withAlpha(40)
                                    : Colors.grey[300],
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  widget.isUser
                                      ? Colors.white
                                      : Colors.black54,
                                ),
                                minHeight: 3,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _formatDuration(_duration),
                                style: TextStyle(
                                  color: widget.isUser
                                      ? Colors.white.withAlpha(180)
                                      : Colors.black54,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                    ),
                  ],
                ),
              ],
            ),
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

// More efficient sound waves implementation
class OptimizedSoundWaves extends StatefulWidget {
  final Color color;
  final List<double> heights;

  const OptimizedSoundWaves({
    super.key,
    required this.color,
    required this.heights,
  });

  @override
  State<OptimizedSoundWaves> createState() => _OptimizedSoundWavesState();
}

class _OptimizedSoundWavesState extends State<OptimizedSoundWaves> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _animationIndex = 0;
  
  @override
  void initState() {
    super.initState();
    // Use a slower animation to reduce CPU usage
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..addListener(() {
      if (_controller.value == 1.0) {
        _animationIndex = (_animationIndex + 1) % 4;
        _controller.reset();
        _controller.forward();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: OptimizedWaveformPainter(
        heights: widget.heights,
        color: widget.color,
        animationValue: _controller.value,
        animationIndex: _animationIndex,
      ),
      size: const Size(double.infinity, 24),
    );
  }
}

class OptimizedWaveformPainter extends CustomPainter {
  final List<double> heights;
  final Color color;
  final double animationValue;
  final int animationIndex;
  
  OptimizedWaveformPainter({
    required this.heights, 
    required this.color,
    required this.animationValue,
    required this.animationIndex,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;
    
    final barWidth = 3.0;
    final space = 2.0;
    final totalWidth = (barWidth + space) * heights.length;
    final startX = (size.width - totalWidth) / 2;
    
    for (int i = 0; i < heights.length; i++) {
      // Animate only a few bars based on the animation index to reduce calculations
      final heightMultiplier = (i % 4 == animationIndex) 
          ? 0.5 + (animationValue * 0.5) 
          : (i % 4 == (animationIndex + 2) % 4)
              ? 1.0 - (animationValue * 0.5)
              : 0.7;
      
      final height = heights[i] * heightMultiplier;
      final left = startX + i * (barWidth + space);
      final top = (size.height - height) / 2; // Center vertically
      
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, height),
        const Radius.circular(1.5),
      );
      
      canvas.drawRRect(rect, paint);
    }
  }
  
  @override
  bool shouldRepaint(OptimizedWaveformPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue || 
           oldDelegate.animationIndex != animationIndex;
  }
}

// Add a custom painter for more efficient audio level visualization
class AudioLevelsPainter extends CustomPainter {
  final List<double> levels;
  final Color color;
  
  AudioLevelsPainter({required this.levels, required this.color});
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    
    final barWidth = 3.0;
    final space = 1.0;
    final totalWidth = (barWidth + space) * levels.length;
    final startX = (size.width - totalWidth) / 2;
    
    for (int i = 0; i < levels.length; i++) {
      final height = size.height * levels[i];
      final left = startX + i * (barWidth + space);
      final top = size.height - height;
      
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, height),
        const Radius.circular(1.5),
      );
      
      canvas.drawRRect(rect, paint);
    }
  }
  
  @override
  bool shouldRepaint(AudioLevelsPainter oldDelegate) {
    // Only repaint if the levels have changed significantly
    if (oldDelegate.levels.length != levels.length) return true;
    
    // Check a few sample points instead of the entire array
    const samplePoints = [0, 10, 20, 29];
    for (final i in samplePoints) {
      if (i < levels.length && i < oldDelegate.levels.length) {
        if ((levels[i] - oldDelegate.levels[i]).abs() > 0.2) return true;
      }
    }
    return false;
  }
}