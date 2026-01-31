import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:animated_bottom_navigation_bar/animated_bottom_navigation_bar.dart';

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
            debugPrint(
                'Unread messages status: $_hasUnreadMessages (${snapshot.docs.length} unread)');
          });
        }
      });
    } catch (e) {
      debugPrint('Error checking for unread messages: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Indices in the app:
    // 0: Home (FAB)
    // 1: Bookings
    // 2: Inbox
    // 3: Notifications
    // 4: Me

    // The bottom bar will display icons for indices 1, 2, 3, 4.
    // They correspond to indices 0, 1, 2, 3 in the bottom bar's list.
    final iconList = [
      _selectedIndex == 1 ? UniconsSolid.clock : UniconsLine.clock,
      _selectedIndex == 2
          ? UniconsSolid.comment_dots
          : UniconsLine.comment_dots,
      _selectedIndex == 3 ? UniconsLine.bell : UniconsLine.bell,
      _selectedIndex == 4 ? UniconsLine.user : UniconsLine.user,
    ];

    return AnimatedBottomNavigationBar.builder(
      itemCount: iconList.length,
      tabBuilder: (int index, bool isActive) {
        final color = isActive ? const Color(0xFF003B73) : Colors.grey;
        // Map local index to app index to check for badges
        // 0 -> 1 (Bookings)
        // 1 -> 2 (Inbox)
        // 2 -> 3 (Notifications)
        // 3 -> 4 (Me)
        bool showBadge = false;
        if (index == 1) showBadge = _hasUnreadMessages;
        if (index == 2) showBadge = _hasUnreadNotifications;

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  iconList[index],
                  size: 24,
                  color: color,
                ),
                if (showBadge && !isActive)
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
            const SizedBox(height: 4),
            Text(
              _getLabel(index),
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: color,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            )
          ],
        );
      },
      backgroundColor: Colors.white,
      activeIndex: _bottomBarIndex,
      splashColor: const Color(0xFF003B73).withOpacity(0.1),
      notchAndCornersAnimation: null, // Basic animation
      splashSpeedInMilliseconds: 300,
      notchSmoothness: NotchSmoothness.defaultEdge,
      gapLocation: GapLocation.center,
      leftCornerRadius: 0,
      rightCornerRadius: 0,
      onTap: (index) {
        // Map back to app indices:
        // 0 -> 1
        // 1 -> 2
        // 2 -> 3
        // 3 -> 4
        widget.onItemSelected(index + 1);
      },
      shadow: BoxShadow(
        offset: const Offset(0, 1),
        blurRadius: 12,
        spreadRadius: 0.5,
        color: Colors.grey.withOpacity(0.2),
      ),
    );
  }

  // Helper to map bottom bar index to existing app index logic
  // Returns -1 if Home (0) is selected, so no bottom bar item is highlighted
  int get _bottomBarIndex {
    if (widget.selectedIndex == 0) return -1;
    return widget.selectedIndex - 1;
  }

  // Helper for internal state check (syntactic sugar)
  int get _selectedIndex => widget.selectedIndex;

  String _getLabel(int index) {
    switch (index) {
      case 0:
        return 'Bookings';
      case 1:
        return 'Inbox';
      case 2:
        return 'Notifications';
      case 3:
        return 'Me';
      default:
        return '';
    }
  }
}
