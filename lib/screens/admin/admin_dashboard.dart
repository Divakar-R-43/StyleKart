
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'product_management_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  bool checkingAdmin = true;
  bool isAdmin = false;
  String errorMessage = '';
  String salesPeriod = 'Daily';

  @override
  void initState() {
    super.initState();
    checkAdmin();
  }

  Future<void> checkAdmin() async {
    setState(() {
      checkingAdmin = true;
      errorMessage = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login again.');
      }

      final adminDoc = await FirebaseFirestore.instance
          .collection('admins')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      setState(() {
        isAdmin = adminDoc.exists &&
            adminDoc.data()?['role'] == 'admin';

        if (!isAdmin) {
          errorMessage = 'Admin access required.';
        }

        checkingAdmin = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isAdmin = false;
        errorMessage = e.toString();
        checkingAdmin = false;
      });
    }
  }

  void openProductManagement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ProductManagementScreen(),
      ),
    );
  }

  Future<void> updateStatus(
    DocumentReference reference,
    String status,
  ) async {
    try {
      await reference.update({'status': status});

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order updated to $status')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    }
  }

  DateTime? getOrderDate(Map<String, dynamic> order) {
    final value = order['createdAt'];

    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return null;
  }

  double getOrderAmount(Map<String, dynamic> order) {
    final amount = order['totalAmount'];
    return amount is num ? amount.toDouble() : 0;
  }

  String getCustomerEmail(
    Map<String, dynamic> order,
    QueryDocumentSnapshot doc,
  ) {
    final email = order['customerEmail']?.toString();

    if (email != null &&
        email.isNotEmpty &&
        email != 'No email') {
      return email;
    }

    final uid = doc.reference.parent.parent?.id;
    return uid == null ? 'Unknown Customer' : 'User: $uid';
  }

  String getCustomerName(Map<String, dynamic> order) {
    final name = order['customerName']?.toString();

    if (name != null && name.isNotEmpty && name != 'Customer') {
      return name;
    }

    return 'Customer';
  }

  String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Widget statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildProductManagementButton() {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 5),
      elevation: 3,
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: const CircleAvatar(
          radius: 25,
          backgroundColor: Colors.pink,
          child: Icon(
            Icons.inventory_2,
            color: Colors.white,
          ),
        ),
        title: const Text(
          'Product Management',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        subtitle: const Text(
          'Add, edit and delete store products',
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: Colors.pink,
        ),
        onTap: openProductManagement,
      ),
    );
  }

  Widget buildAnalytics(List<QueryDocumentSnapshot> orders) {
    int totalOrders = orders.length;
    int pendingOrders = 0;
    int deliveredOrders = 0;
    double totalRevenue = 0;

    for (final doc in orders) {
      final order = doc.data() as Map<String, dynamic>;
      final status = order['status'] ?? 'Placed';

      totalRevenue += getOrderAmount(order);

      if (status == 'Placed' ||
          status == 'Processing' ||
          status == 'Shipped') {
        pendingOrders++;
      }

      if (status == 'Delivered') {
        deliveredOrders++;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Analytics Overview',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            statCard('Total Orders', '$totalOrders',
                Icons.shopping_bag, Colors.blue),
            statCard('Total Revenue',
                '₹${totalRevenue.toStringAsFixed(0)}',
                Icons.currency_rupee, Colors.green),
            statCard('Pending Orders', '$pendingOrders',
                Icons.pending_actions, Colors.orange),
            statCard('Delivered Orders', '$deliveredOrders',
                Icons.check_circle, Colors.teal),
          ],
        ),
        buildSalesChart(orders),
        buildTopSellingProducts(orders),
        buildCustomerSalesReport(orders),
      ],
    );
  }

  Widget buildSalesChart(List<QueryDocumentSnapshot> orders) {
    final now = DateTime.now();

    late List<DateTime> starts;
    late List<String> labels;

    if (salesPeriod == 'Daily') {
      starts = List.generate(
        7,
        (i) => DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: 6 - i)),
      );

      labels = starts.map((date) {
        const days = [
          'Mon', 'Tue', 'Wed', 'Thu',
          'Fri', 'Sat', 'Sun'
        ];
        return days[date.weekday - 1];
      }).toList();
    } else if (salesPeriod == 'Weekly') {
      final today = DateTime(now.year, now.month, now.day);
      final currentMonday =
          today.subtract(Duration(days: today.weekday - 1));

      starts = List.generate(
        4,
        (i) => currentMonday.subtract(Duration(days: (3 - i) * 7)),
      );

      labels = List.generate(4, (i) => 'Week ${i + 1}');
    } else {
      starts = List.generate(
        6,
        (i) => DateTime(now.year, now.month - (5 - i), 1),
      );

      labels = starts.map((date) {
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ];
        return months[date.month - 1];
      }).toList();
    }

    final sales = List<double>.filled(starts.length, 0);

    for (final doc in orders) {
      final order = doc.data() as Map<String, dynamic>;
      final date = getOrderDate(order);

      if (date == null) continue;

      int index = -1;

      if (salesPeriod == 'Daily') {
        final difference = DateTime(now.year, now.month, now.day)
            .difference(DateTime(date.year, date.month, date.day))
            .inDays;

        if (difference >= 0 && difference < 7) {
          index = 6 - difference;
        }
      } else if (salesPeriod == 'Weekly') {
        final orderDay = DateTime(date.year, date.month, date.day);
        final difference = orderDay.difference(starts[0]).inDays;

        if (difference >= 0 && difference < 28) {
          index = difference ~/ 7;
        }
      } else {
        final monthDifference =
            (date.year - starts[0].year) * 12 +
            date.month - starts[0].month;

        if (monthDifference >= 0 && monthDifference < 6) {
          index = monthDifference;
        }
      }

      if (index >= 0 && index < sales.length) {
        sales[index] += getOrderAmount(order);
      }
    }

    final maxSales = sales.fold<double>(
      0,
      (previous, current) =>
          current > previous ? current : previous,
    );

    final chartMax = maxSales == 0 ? 1.0 : maxSales;

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sales Analytics',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Revenue based on order date',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: ['Daily', 'Weekly', 'Monthly'].map((period) {
                return ChoiceChip(
                  label: Text(period),
                  selected: salesPeriod == period,
                  selectedColor: Colors.pink.shade100,
                  onSelected: (value) {
                    setState(() {
                      salesPeriod = period;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 25),
            SizedBox(
              height: 190,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(sales.length, (index) {
                  final amount = sales[index];
                  final barHeight = (amount / chartMax) * 125;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            amount >= 1000
                                ? '₹${(amount / 1000).toStringAsFixed(1)}k'
                                : '₹${amount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            height: amount == 0 ? 3 : barHeight,
                            decoration: BoxDecoration(
                              color: Colors.pink,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            labels[index],
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Total Sales: ₹${sales.fold<double>(0, (a, b) => a + b).toStringAsFixed(0)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.pink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildTopSellingProducts(List<QueryDocumentSnapshot> orders) {
    final Map<String, int> productSales = {};

    for (final doc in orders) {
      final order = doc.data() as Map<String, dynamic>;
      final items = order['items'] as List<dynamic>? ?? [];

      for (final item in items) {
        if (item is! Map<String, dynamic>) continue;

        final name = item['name']?.toString() ?? 'Product';
        final quantity = item['quantity'];
        final qty = quantity is num ? quantity.toInt() : 1;

        productSales[name] = (productSales[name] ?? 0) + qty;
      }
    }

    final sortedProducts = productSales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topProducts = sortedProducts.take(5).toList();

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Top Selling Products',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            if (topProducts.isEmpty)
              const Text('No product sales available'),
            ...topProducts.asMap().entries.map((entry) {
              final index = entry.key;
              final product = entry.value;

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.pink.shade100,
                  child: Text('${index + 1}'),
                ),
                title: Text(
                  product.key,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: Text(
                  '${product.value} Sold',
                  style: const TextStyle(
                    color: Colors.pink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget buildCustomerSalesReport(List<QueryDocumentSnapshot> orders) {
    double reportRevenue = 0;
    final Map<String, Map<String, dynamic>> customers = {};
    final Map<String, Map<String, dynamic>> dailySales = {};

    for (final doc in orders) {
      final order = doc.data() as Map<String, dynamic>;
      final amount = getOrderAmount(order);
      final email = getCustomerEmail(order, doc);
      final name = getCustomerName(order);
      final date = getOrderDate(order);

      reportRevenue += amount;

      if (!customers.containsKey(email)) {
        customers[email] = {
          'name': name,
          'email': email,
          'orders': 0,
          'revenue': 0.0,
        };
      }

      customers[email]!['orders'] =
          (customers[email]!['orders'] as int) + 1;

      customers[email]!['revenue'] =
          (customers[email]!['revenue'] as double) + amount;

      if (date != null) {
        final dateKey = formatDate(date);

        if (!dailySales.containsKey(dateKey)) {
          dailySales[dateKey] = {
            'orders': 0,
            'revenue': 0.0,
          };
        }

        dailySales[dateKey]!['orders'] =
            (dailySales[dateKey]!['orders'] as int) + 1;

        dailySales[dateKey]!['revenue'] =
            (dailySales[dateKey]!['revenue'] as double) + amount;
      }
    }

    final customerList = customers.values.toList()
      ..sort((a, b) =>
          (b['revenue'] as double).compareTo(a['revenue'] as double));

    final dateList = dailySales.entries.toList()
      ..sort((a, b) {
        final dateA = a.key.split('/');
        final dateB = b.key.split('/');

        final valueA = DateTime(
          int.parse(dateA[2]),
          int.parse(dateA[1]),
          int.parse(dateA[0]),
        );

        final valueB = DateTime(
          int.parse(dateB[2]),
          int.parse(dateB[1]),
          int.parse(dateB[0]),
        );

        return valueB.compareTo(valueA);
      });

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customer Sales Report',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Customer-wise and date-wise order summary',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.pink.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Report Total Revenue',
                    style: TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹${reportRevenue.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      color: Colors.pink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text('Total Customers: ${customerList.length}'),
                  Text('Total Orders: ${orders.length}'),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Date-wise Sales',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (dateList.isEmpty)
              const Text('No date-wise sales available'),
            ...dateList.map((entry) {
              final data = entry.value;

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Colors.pink,
                  child: Icon(
                    Icons.calendar_today,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                title: Text(
                  entry.key,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${data['orders']} Orders'),
                trailing: Text(
                  '₹${(data['revenue'] as double).toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
            const Divider(height: 30),
            const Text(
              'Customer-wise Sales',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (customerList.isEmpty)
              const Text('No customer sales available'),
            ...customerList.map((customer) {
              return Card(
                color: Colors.grey.shade50,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.pink,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  title: Text(
                    customer['name'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(customer['email'].toString()),
                      Text('${customer['orders']} Orders'),
                    ],
                  ),
                  trailing: Text(
                    '₹${(customer['revenue'] as double).toStringAsFixed(0)}',
                    style: const TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget buildOrderCard(QueryDocumentSnapshot doc) {
    final order = doc.data() as Map<String, dynamic>;
    final items = order['items'] as List<dynamic>? ?? [];
    final status = order['status'] ?? 'Placed';

    const statuses = [
      'Placed',
      'Processing',
      'Shipped',
      'Delivered',
      'Cancelled',
    ];

    final selectedStatus =
        statuses.contains(status) ? status : 'Placed';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(left: 16, right: 16, bottom: 14),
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
            const SizedBox(height: 8),
            Text('Customer: ${getCustomerName(order)}'),
            Text('Email: ${getCustomerEmail(order, doc)}'),
            const SizedBox(height: 10),
            ...items.map((item) {
              final product = item as Map<String, dynamic>;

              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '${product['name'] ?? 'Product'} × ${product['quantity'] ?? 1}',
                ),
              );
            }),
            const Divider(),
            Text(
              'Total: ₹${order['totalAmount'] ?? 0}',
              style: const TextStyle(
                color: Colors.pink,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text('Address: ${order['deliveryAddress'] ?? 'N/A'}'),
            const SizedBox(height: 12),
            const Text(
              'Order Status',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: selectedStatus,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ),
              items: statuses.map((value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  updateStatus(doc.reference, value);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (checkingAdmin) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!isAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Admin Dashboard'),
          backgroundColor: Colors.pink,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock, color: Colors.red, size: 55),
                const SizedBox(height: 15),
                Text(errorMessage, textAlign: TextAlign.center),
                const SizedBox(height: 15),
                ElevatedButton(
                  onPressed: checkAdmin,
                  child: const Text('Check Again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'StyleKart Admin',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.pink,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: checkAdmin,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collectionGroup('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Orders Error:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final orders = snapshot.data?.docs ?? [];

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildProductManagementButton(),
                buildAnalytics(orders),
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Recent Customer Orders',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (orders.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text('No customer orders found'),
                    ),
                  )
                else
                  ...orders.map(buildOrderCard),
                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }
}
