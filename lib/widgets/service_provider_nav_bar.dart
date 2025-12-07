import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ServiceProviderNavBar extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final PageController pageController;
  final bool showJobsBadge;

  const ServiceProviderNavBar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.pageController,
    this.showJobsBadge = false,
  });

  @override
  State<ServiceProviderNavBar> createState() => _ServiceProviderNavBarState();
}

class _ServiceProviderNavBarState extends State<ServiceProviderNavBar> {
  bool _hasUnreadMessages = false;

  @override
  void initState() {
    super.initState();
    _checkForUnreadMessages();
  }

  Future<void> _checkForUnreadMessages() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      FirebaseFirestore.instance
          .collection('chat_rooms')
          .where('providerId', isEqualTo: userId)
          .where('unreadProviderMessages', isGreaterThan: 0)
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

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> navItems = [
      {
        'icon': UniconsLine.home,
        'activeIcon': UniconsSolid.house_user,
        'label': 'Home',
      },
      {
        'icon': UniconsLine.briefcase,
        'activeIcon': UniconsSolid.briefcase,
        'label': 'Jobs',
        'hasBadge': widget.showJobsBadge,
      },
      {
        'icon': UniconsLine.comment_dots,
        'activeIcon': UniconsSolid.comment_dots,
        'label': 'Messages',
        'hasBadge': _hasUnreadMessages,
      },
      {
        'icon': UniconsLine.user_circle,
        'activeIcon': UniconsLine.user_circle,
        'label': 'Me',
      },
    ];

    // Get the bottom insets (safe area)
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    
    return SafeArea(
      child: Material(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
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
              // Additional padding for system UI
              if (bottomInset > 0)
                Container(
                  height: bottomInset,
                  color: Colors.white,
                ),
            ],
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
      onTap: () {
        widget.onItemSelected(index);
        if (widget.pageController.hasClients) {
          widget.pageController.jumpToPage(index);
        }
      },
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
