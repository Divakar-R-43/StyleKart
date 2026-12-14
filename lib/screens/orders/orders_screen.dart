
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please login')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Orders',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.pink,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Something went wrong'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.pink),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No orders found'));
          }

          final orders = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final doc = orders[index];
              final order = doc.data() as Map<String, dynamic>;

              final items = order['items'] as List<dynamic>? ?? [];
              final status = order['status'] ?? 'Placed';
              final total = order['totalAmount'] ?? 0;
              final address = order['deliveryAddress'] ?? '';
              final timestamp = order['createdAt'] as Timestamp?;
              final date = timestamp?.toDate();

              final statusColor = status == 'Delivered'
                  ? Colors.green
                  : status == 'Cancelled'
                      ? Colors.red
                      : Colors.orange;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #${order['orderId'] ?? doc.id}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),

                      ...items.map((item) {
                        final product = item as Map<String, dynamic>;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.shopping_bag,
                                color: Colors.pink,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${product['name']} × ${product['quantity']}',
                                ),
                              ),
                              Text(
                                '₹${(product['price'] ?? 0) * (product['quantity'] ?? 1)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      const Divider(),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '₹$total',
                            style: const TextStyle(
                              color: Colors.pink,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Icon(Icons.local_shipping, color: statusColor),
                          const SizedBox(width: 8),
                          Text(
                            status,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),
                      Text('Delivery Address: $address'),
                      const SizedBox(height: 8),
                      Text('Payment: ${order['paymentMethod'] ?? 'N/A'}'),

                      if (date != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Order Date: ${date.day}/${date.month}/${date.year}',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],

                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.pink,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.location_searching),
                          label: const Text('Track Order'),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (context) {
                                return OrderTrackingSheet(
                                  status: status,
                                  orderId: order['orderId'] ?? doc.id,
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class OrderTrackingSheet extends StatelessWidget {
  final String status;
  final String orderId;

  const OrderTrackingSheet({
    super.key,
    required this.status,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Placed',
      'Processing',
      'Shipped',
      'Delivered',
    ];

    final currentStep = steps.indexOf(status);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Track Your Order',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text('Order ID: $orderId'),
          const SizedBox(height: 24),

          if (status == 'Cancelled')
            const Text(
              'This order has been cancelled.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            )
          else
            ...List.generate(steps.length, (index) {
              final completed = currentStep >= index;

              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Row(
                  children: [
                    Icon(
                      completed
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: completed ? Colors.green : Colors.grey,
                      size: 28,
                    ),
                    const SizedBox(width: 14),
                    Text(
                      steps[index],
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: completed
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: completed ? Colors.green : Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    );
  }
}
