
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final addressController = TextEditingController();

  bool isLoading = false;
  bool orderPlaced = false;

  String orderId = '';
  double totalAmount = 0;

  List<Map<String, dynamic>> cartItems = [];

  @override
  void initState() {
    super.initState();
    loadCart();
  }

  @override
  void dispose() {
    addressController.dispose();
    super.dispose();
  }

  Future<void> loadCart() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('products')
          .get();

      final items = <Map<String, dynamic>>[];
      double total = 0;

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final quantity =
            (data['cartCount'] as num?)?.toInt() ?? 0;

        if (quantity > 0) {
          final price =
              (data['price'] as num?)?.toDouble() ?? 0;

          items.add({
            'productId': doc.id,
            'name': data['name'] ?? 'Product',
            'price': price,
            'quantity': quantity,
            'image': data['image'] ?? '',
          });

          total += price * quantity;
        }
      }

      if (!mounted) return;

      setState(() {
        cartItems = items;
        totalAmount = total;
      });
    } catch (e) {
      debugPrint('Cart loading error: $e');
    }
  }

  Future<void> placeOrder() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      showMessage('Please login again.');
      return;
    }

    if (addressController.text.trim().isEmpty) {
      showMessage('Please enter your delivery address.');
      return;
    }

    if (cartItems.isEmpty) {
      showMessage('Your cart is empty.');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      final orderRef = userRef.collection('orders').doc();

      final batch = FirebaseFirestore.instance.batch();

      batch.set(orderRef, {
        'orderId': orderRef.id,

        // Customer Details
        'customerUid': user.uid,
        'customerEmail': user.email ?? 'No email',
        'customerName': user.displayName ?? 'Customer',

        // Order Details
        'items': cartItems,
        'totalAmount': totalAmount,
        'deliveryAddress': addressController.text.trim(),
        'paymentMethod': 'Cash on Delivery',
        'status': 'Placed',
        'createdAt': FieldValue.serverTimestamp(),
      });

      for (final item in cartItems) {
        final productRef = userRef
            .collection('products')
            .doc(item['productId']);

        batch.update(productRef, {
          'cartCount': 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (!mounted) return;

      setState(() {
        orderId = orderRef.id;
        orderPlaced = true;
      });
    } catch (e) {
      if (!mounted) return;
      showMessage('Order failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        backgroundColor: Colors.pink,
        foregroundColor: Colors.white,
      ),
      body: orderPlaced
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 90,
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Order Placed Successfully!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 15),
                    const Text('Your Order ID:'),
                    SelectableText(
                      orderId,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Total: ₹${totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 25),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text('Continue Shopping'),
                    ),
                  ],
                ),
              ),
            )
          : cartItems.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Delivery Address',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: addressController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Enter your delivery address',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      const Text(
                        'Order Summary',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 15),
                      ...cartItems.map((item) {
                        return ListTile(
                          title: Text(item['name']),
                          subtitle: Text(
                            'Quantity: ${item['quantity']}',
                          ),
                          trailing: Text(
                            '₹${(item['price'] * item['quantity']).toStringAsFixed(2)}',
                          ),
                        );
                      }),
                      const Divider(),
                      const ListTile(
                        title: Text('Delivery'),
                        trailing: Text('Free'),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text(
                          'Total Amount',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        trailing: Text(
                          '₹${totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.pink,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      const ListTile(
                        title: Text('Payment Method'),
                        subtitle: Text('Cash on Delivery'),
                        leading: Icon(
                          Icons.local_shipping_outlined,
                        ),
                      ),
                      const SizedBox(height: 25),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: isLoading ? null : placeOrder,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.pink,
                            foregroundColor: Colors.white,
                          ),
                          child: isLoading
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : const Text('PLACE ORDER'),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
