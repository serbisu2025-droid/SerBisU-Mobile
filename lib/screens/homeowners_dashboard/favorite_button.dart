import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';

class FavoriteButton extends StatefulWidget {
  final String providerId;
  final Map<String, dynamic> providerData;

  const FavoriteButton({
    super.key,
    required this.providerId, 
    required this.providerData,
  });

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _checkIfFavorite();
  }

  Future<void> _checkIfFavorite() async {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      try {
        final favoritesDoc = await _firestore
            .collection('homeowners')
            .doc(currentUser.uid)
            .collection('favorites')
            .doc(widget.providerId)
            .get();

        if (mounted) {
          setState(() {
            _isFavorite = favoritesDoc.exists;
          });
        }
      } catch (e) {
        debugPrint('Error checking favorite status: $e');
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final favoritesRef = _firestore
          .collection('homeowners')
          .doc(currentUser.uid)
          .collection('favorites')
          .doc(widget.providerId);

      if (_isFavorite) {
        // Remove from favorites
        await favoritesRef.delete();
        
        Fluttertoast.showToast(
          msg: 'Removed from favorites',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      } else {
        // Add to favorites
        await favoritesRef.set({
          'providerId': widget.providerId,
          'name': widget.providerData['name'],
          'serviceType': widget.providerData['serviceType'],
          'profileImage': widget.providerData['profileImage'],
          'rating': widget.providerData['rating'],
          'addedAt': FieldValue.serverTimestamp(),
        });
        
        Fluttertoast.showToast(
          msg: 'Added to favorites',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      }

      if (mounted) {
        setState(() {
          _isFavorite = !_isFavorite;
        });
      }
    } catch (e) {
      debugPrint('Error toggling favorite: $e');
      Fluttertoast.showToast(
        msg: 'Error updating favorites: ${e.toString()}',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isLoading ? null : _toggleFavorite,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.grey,
                  ),
                )
              : Icon(
                  _isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: _isFavorite ? Colors.red : Colors.grey,
                  size: 22,
                ),
        ),
      ),
    );
  }
} 