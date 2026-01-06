import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentService {
  // This would be your actual API key from GCash or your payment provider
  // In production, this should be securely stored or fetched from a backend
  static const String _apiKey = 'your_gcash_api_key';
  static const String _apiBaseUrl = 'https://api.sandbox.gcash.com/v1'; // Sandbox URL

  // Create a payment intent
  Future<Map<String, dynamic>> createGCashPaymentIntent({
    required double amount, 
    required String description,
    required String customerName,
    required String customerEmail,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_apiBaseUrl/payments'),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'amount': amount,
          'currency': 'PHP',
          'description': description,
          'customer': {
            'name': customerName,
            'email': customerEmail,
          },
          'return_url': 'https://yourdomain.com/payment-success',
          'cancel_url': 'https://yourdomain.com/payment-cancel',
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to create payment: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error creating payment: $e');
    }
  }

  // Process GCash payment with WebView
  Future<bool> processGCashPayment({
    required BuildContext context,
    required double amount,
    required String description,
    required String bookingId,
    required String customerName,
    required String customerEmail,
  }) async {
    try {
      // For demo purposes, we'll simulate a payment response
      // In production, you would call createGCashPaymentIntent and get a real checkout URL
      
      final bool paymentResult = await _showGCashWebView(
        context: context,
        checkoutUrl: 'https://api.sandbox.gcash.com/checkout?mock=success',
        amount: amount,
      );

      if (paymentResult) {
        // Update booking with payment information
        await _updateBookingPaymentStatus(
          bookingId: bookingId,
          paymentStatus: 'Paid',
          paymentMethod: 'GCash',
          amount: amount,
          transactionId: 'gcash_${DateTime.now().millisecondsSinceEpoch}',
        );
        return true;
      } else {
        return false;
      }
    } catch (e) {
      debugPrint('Payment process error: $e');
      return false;
    }
  }

  // Show WebView for GCash payment processing
  Future<bool> _showGCashWebView({
    required BuildContext context,
    required String checkoutUrl,
    required double amount,
  }) async {
    bool paymentSuccess = false;
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.8,
            width: MediaQuery.of(context).size.width * 0.9,
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16.0),
                      child: Text(
                        'GCash Payment',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
                Expanded(
                  child: InAppWebView(
                    initialUrlRequest: URLRequest(
                      url: WebUri(checkoutUrl),
                    ),
                    initialOptions: InAppWebViewGroupOptions(
                      crossPlatform: InAppWebViewOptions(
                        useShouldOverrideUrlLoading: true,
                        mediaPlaybackRequiresUserGesture: false,
                      ),
                    ),
                    onLoadStop: (controller, url) {
                      // Check for success or failure URL
                      if (url.toString().contains('payment-success')) {
                        paymentSuccess = true;
                        Navigator.pop(context);
                      } else if (url.toString().contains('payment-cancel')) {
                        paymentSuccess = false;
                        Navigator.pop(context);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    
    return paymentSuccess;
  }

  // Update booking with payment information
  Future<void> _updateBookingPaymentStatus({
    required String bookingId,
    required String paymentStatus,
    required String paymentMethod,
    required double amount,
    required String transactionId,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({
        'paymentDetails': {
          'status': paymentStatus,
          'method': paymentMethod,
          'amount': amount,
          'transactionId': transactionId,
          'timestamp': FieldValue.serverTimestamp(),
        }
      });
    } catch (e) {
      debugPrint('Error updating booking payment status: $e');
      throw Exception('Failed to update payment status');
    }
  }
} 