import 'dart:async';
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
  StreamSubscription? _unreadSubscription; // Added
  final FirebaseFirestore _firestore = FirebaseFirestore.instance; // Added

  @override
  void initState() {
    super.initState();
    _checkForUnreadNotifications();
    _checkForUnreadMessages();
  }

  @override
  void dispose() {
    _unreadSubscription?.cancel(); // Added
    super.dispose();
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
      // debugPrint('Error checking for unread notifications: $e');
    }
  }

  Future<void> _checkForUnreadMessages() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Cancel previous subscription if it exists
      _unreadSubscription?.cancel();

      _unreadSubscription = _firestore
          .collection('chat_rooms')
          .where(Filter.or(
            Filter('workerId', isEqualTo: user.uid),
            Filter('customerId', isEqualTo: user.uid),
            Filter('homeownerId', isEqualTo: user.uid),
            Filter('userId', isEqualTo: user.uid),
            Filter('customerUid', isEqualTo: user.uid),
          ))
          .snapshots()
          .listen((snapshot) {
        bool hasUnread = false;

        // Sort documents by lastMessageTime before processing
        final filteredDocs = snapshot.docs.toList();
        filteredDocs.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>?;
          final bData = b.data() as Map<String, dynamic>?;
          final aTime =
              aData?['lastMessageTime'] as Timestamp? ?? Timestamp.now();
          final bTime =
              bData?['lastMessageTime'] as Timestamp? ?? Timestamp.now();
          return bTime.compareTo(aTime);
        });

        for (var doc in filteredDocs) {
          // Changed from snapshot.docs to filteredDocs
          final data = doc.data() as Map<String, dynamic>?;
          if (data == null) continue;

          // Check for worker unread
          if (data['workerId'] == user.uid) {
            // Only count if not soft-deleted by worker
            if (data['deletedByWorker'] != true) {
              final unreadCount = data['unreadWorkerMessages'] ?? 0;
              if (unreadCount > 0) {
                hasUnread = true;
                break;
              }
            }
          }

          // Check for customer/homeowner unread
          final isCustomer = data['customerId'] == user.uid ||
              data['homeownerId'] == user.uid ||
              data['userId'] == user.uid ||
              data['customerUid'] == user.uid;

          if (isCustomer) {
            // Only count if not soft-deleted by homeowner
            if (data['deletedByHomeowner'] != true) {
              final unreadCount = data['unreadCustomerMessages'] ?? 0;
              if (unreadCount > 0) {
                hasUnread = true;
                break;
              }
            }
          }
        }

        if (mounted) {
          setState(() {
            _hasUnreadMessages = snapshot.docs.isNotEmpty;
          });
        }
      });
    } catch (e) {
      debugPrint('Error checking for unread messages: $e');
    }
  }

  // Nav items: index 0=Home, 1=Bookings, 2=Inbox, 3=Notice, 4=Me
  static final _navItems = [
    _NavItem(
        label: 'Home',
        icon: UniconsLine.home,
        activeIcon: UniconsLine.home_alt),
    _NavItem(
        label: 'Bookings',
        icon: UniconsLine.clock,
        activeIcon: UniconsLine.clock_nine),
    _NavItem(
        label: 'Inbox',
        icon: UniconsLine.comment_dots,
        activeIcon: UniconsLine.comment_alt_dots),
    _NavItem(
        label: 'Notice',
        icon: UniconsLine.bell,
        activeIcon: UniconsLine.bell_slash),
    _NavItem(
        label: 'Me',
        icon: UniconsLine.user,
        activeIcon: UniconsLine.user_circle),
  ];

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF003B73);
    const inactiveColor = Color(0xFF9E9E9E);
    const navBg = Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: navBg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_navItems.length, (i) {
              final item = _navItems[i];
              final isActive = widget.selectedIndex == i;
              final showBadge = (i == 2 && _hasUnreadMessages) ||
                  (i == 3 && _hasUnreadNotifications);

              return Expanded(
                child: InkWell(
                  onTap: () => widget.onItemSelected(i),
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                isActive ? item.activeIcon : item.icon,
                                key: ValueKey(isActive),
                                size: 24,
                                color: isActive ? activeColor : inactiveColor,
                              ),
                            ),
                            if (showBadge)
                              Positioned(
                                top: -3,
                                right: -4,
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
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: isActive ? activeColor : inactiveColor,
                            fontWeight:
                                isActive ? FontWeight.w600 : FontWeight.w400,
                          ),
                          child: Text(item.label),
                        ),
                        const SizedBox(height: 2),
                        // Active indicator dot
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          height: 3,
                          width: isActive ? 20 : 0,
                          decoration: BoxDecoration(
                            color: activeColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}
