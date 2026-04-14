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
          });
        }
      });
    } catch (e) {
      debugPrint('Error checking for unread messages: $e');
    }
  }

  // Nav items: index 0=Home, 1=Bookings, 2=Inbox, 3=Notice, 4=Me
  static final _navItems = [
    _NavItem(label: 'Home', icon: UniconsLine.home, activeIcon: UniconsLine.home_alt),
    _NavItem(label: 'Bookings', icon: UniconsLine.clock, activeIcon: UniconsLine.clock_nine),
    _NavItem(label: 'Inbox', icon: UniconsLine.comment_dots, activeIcon: UniconsLine.comment_alt_dots),
    _NavItem(label: 'Notice', icon: UniconsLine.bell, activeIcon: UniconsLine.bell_slash),
    _NavItem(label: 'Me', icon: UniconsLine.user, activeIcon: UniconsLine.user_circle),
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
              final showBadge =
                  (i == 2 && _hasUnreadMessages) ||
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
                            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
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
