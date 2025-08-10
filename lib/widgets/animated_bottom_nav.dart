import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AnimatedBottomNav extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  const AnimatedBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  State<AnimatedBottomNav> createState() => _AnimatedBottomNavState();
}

class _AnimatedBottomNavState extends State<AnimatedBottomNav> {
  bool _hasUnreadNotifications = false;
  bool _hasUnreadMessages = false;
  
  @override
  void initState() {
    super.initState();
    _checkForUnreadNotifications();
    _checkForUnreadMessages();
  }
  
  Future<void> _checkForUnreadNotifications() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .snapshots()
          .listen((snapshot) {
            if (mounted) {
              setState(() {
                _hasUnreadNotifications = snapshot.docs.isNotEmpty;
              });
            }
          });
    } catch (e) {
      debugPrint('Error checking for unread notifications: $e');
    }
  }

  Future<void> _checkForUnreadMessages() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      FirebaseFirestore.instance
          .collection('chat_rooms')
          .where('customerId', isEqualTo: userId)
          .where('unreadCustomerMessages', isGreaterThan: 0)
          .snapshots()
          .listen((snapshot) {
            if (mounted) {
              setState(() {
                _hasUnreadMessages = snapshot.docs.isNotEmpty;
                debugPrint('Unread messages status: $_hasUnreadMessages (${snapshot.docs.length} unread)');
              });
            }
          });
    } catch (e) {
      debugPrint('Error checking for unread messages: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> navItems = [
      {
        'icon': UniconsLine.home,
        'activeIcon': UniconsSolid.house_user,
        'label': 'Home',
      },
      {
        'icon': UniconsLine.clock,
        'activeIcon': UniconsSolid.clock,
        'label': 'Bookings',
      },
      {
        'icon': UniconsLine.comment_dots,
        'activeIcon': UniconsSolid.comment_dots,
        'label': 'Messages',
        'hasBadge': _hasUnreadMessages,
      },
      {
        'icon': UniconsLine.bell,
        'activeIcon': UniconsLine.bell,
        'label': 'Notifications',
        'hasBadge': _hasUnreadNotifications,
      },
      {
        'icon': UniconsLine.user,
        'activeIcon': UniconsLine.user,
        'label': 'Me',
      },
    ];

    // Get the bottom padding (safe area)
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    
    return Material(
      color: Colors.white,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(
              color: Colors.grey[200]!,
              width: 1,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: SizedBox(
            height: 65, // Increased height for better visibility and touch targets
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(
                navItems.length,
                (index) => _buildNavItem(
                  context,
                  navItems[index]['icon'],
                  navItems[index]['activeIcon'],
                  navItems[index]['label'],
                  index,
                  navItems[index]['hasBadge'] ?? false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildNavItem(
    BuildContext context,
    IconData icon,
    IconData activeIcon,
    String label,
    int index,
    bool hasBadge,
  ) {
    final isSelected = widget.selectedIndex == index;
    
    return InkWell(
      onTap: () => widget.onItemSelected(index),
      child: SizedBox(
        width: MediaQuery.of(context).size.width / 5,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? activeIcon : icon,
                  color: isSelected ? const Color(0xFF003B73) : Colors.grey[600],
                  size: 24, // Increased icon size
                ),
                if (hasBadge && !isSelected)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4), // Increased spacing
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11, // Slightly larger text
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                color: isSelected ? const Color(0xFF003B73) : Colors.grey[600],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
