
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../products/product_details_screen.dart';
import '../auth/auth_screen.dart';
import '../checkout/checkout_screen.dart';
import '../orders/orders_screen.dart';
import '../profile/profile_screen.dart';
import '../admin/admin_dashboard.dart';
import '../chatbot/chatbot_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;
  bool isLoading = true;

  List<Map<String, dynamic>> products = [];
  Map<String, Map<String, dynamic>> savedProducts = {};

  StreamSubscription? catalogSubscription;
  StreamSubscription? userProductsSubscription;

  final TextEditingController searchController = TextEditingController();

  String searchQuery = '';
  String selectedCategory = 'All';
  String selectedSort = 'Default';

  final List<String> categories = [
    'All',
    'Men',
    'Women',
    'Shoes',
    'Accessories',
  ];

  final List<String> sortOptions = [
    'Default',
    'Price: Low to High',
    'Price: High to Low',
    'Name: A to Z',
    'Name: Z to A',
  ];

  bool catalogLoaded = false;
  bool userProductsLoaded = false;

  String get userId => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  void loadProducts() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() => isLoading = false);
      return;
    }

    final firestore = FirebaseFirestore.instance;

    catalogSubscription = firestore
        .collection('store_products')
        .snapshots()
        .listen(
      (snapshot) {
        final catalog = snapshot.docs.map((doc) {
          final data = doc.data();

          return {
            '_id': doc.id,
            'name': data['name']?.toString() ?? 'Product',
            'price': data['price'] is num
                ? (data['price'] as num).toDouble()
                : double.tryParse(data['price']?.toString() ?? '') ?? 0.0,
            'image': data['image']?.toString() ?? '',
            'description': data['description']?.toString() ?? '',
            'category': data['category']?.toString() ?? '',
          };
        }).toList();

        rebuildProducts(catalog);
        catalogLoaded = true;
        updateLoading();
      },
      onError: (error) {
        debugPrint('Catalog loading error: $error');
        catalogLoaded = true;
        updateLoading();
      },
    );

    userProductsSubscription = firestore
        .collection('users')
        .doc(user.uid)
        .collection('products')
        .snapshots()
        .listen(
      (snapshot) {
        savedProducts = {};

        for (final doc in snapshot.docs) {
          savedProducts[doc.id] = doc.data();
        }

        final catalog = products.map((product) {
          return {
            '_id': product['_id'],
            'name': product['name'],
            'price': product['price'],
            'image': product['image'],
            'description': product['description'],
            'category': product['category'],
          };
        }).toList();

        rebuildProducts(catalog);
        userProductsLoaded = true;
        updateLoading();
      },
      onError: (error) {
        debugPrint('User products loading error: $error');
        userProductsLoaded = true;
        updateLoading();
      },
    );
  }

  void updateLoading() {
    if (mounted && catalogLoaded && userProductsLoaded) {
      setState(() => isLoading = false);
    }
  }

  void rebuildProducts(List<Map<String, dynamic>> catalog) {
    final updatedProducts = catalog.map((product) {
      final id = product['_id'].toString();
      final saved = savedProducts[id] ?? {};

      return {
        ...product,
        'favorite': saved['favorite'] == true,
        'cartCount': saved['cartCount'] is num
            ? (saved['cartCount'] as num).toInt()
            : 0,
      };
    }).toList();

    if (!mounted) return;

    setState(() => products = updatedProducts);
  }

  String productId(Map<String, dynamic> product) {
    return product['_id'].toString();
  }

  Future<void> saveProduct(Map<String, dynamic> product) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('products')
          .doc(productId(product))
          .set({
        'name': product['name'],
        'price': product['price'],
        'image': product['image'],
        'description': product['description'],
        'category': product['category'],
        'favorite': product['favorite'],
        'cartCount': product['cartCount'],
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  Future<void> toggleFavorite(int index) async {
    setState(() {
      products[index]['favorite'] =
          !(products[index]['favorite'] as bool);
    });

    await saveProduct(products[index]);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          products[index]['favorite']
              ? 'Added to Wishlist!'
              : 'Removed from Wishlist!',
        ),
      ),
    );
  }

  Future<void> addToCart(int index) async {
    setState(() {
      products[index]['cartCount'] =
          (products[index]['cartCount'] as int) + 1;
    });

    await saveProduct(products[index]);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Product added to cart!')),
    );
  }

  Future<void> changeQuantity(int index, int change) async {
    setState(() {
      final count = products[index]['cartCount'] as int;
      products[index]['cartCount'] = (count + change).clamp(0, 999);
    });

    await saveProduct(products[index]);
  }

  void goToCheckout() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
    );
  }

  void openOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrdersScreen()),
    );
  }

  void openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void openAdminDashboard() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminDashboard()),
    );
  }

  void openChatbot() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatbotScreen()),
    );
  }

  void openProductDetails(Map<String, dynamic> product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(product: product),
      ),
    );
  }

  Widget productImage(
    String image, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    if (image.startsWith('data:image')) {
      try {
        return Image.memory(
          base64Decode(image.split(',').last),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.image_not_supported),
        );
      } catch (_) {
        return const Icon(Icons.image_not_supported);
      }
    }

    if (image.startsWith('http')) {
      return Image.network(
        image,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.image_not_supported),
      );
    }

    return Container(
      width: width,
      height: height,
      color: Colors.grey.shade200,
      child: const Icon(Icons.shopping_bag, size: 35),
    );
  }

  List<Map<String, dynamic>> get recommendedProducts {
    if (products.isEmpty) return [];

    final Map<String, int> categoryScores = {};

    for (final product in products) {
      final category = product['category'].toString().trim();

      if (category.isEmpty) continue;

      if (product['favorite'] == true) {
        categoryScores[category] =
            (categoryScores[category] ?? 0) + 3;
      }

      if ((product['cartCount'] as int) > 0) {
        categoryScores[category] =
            (categoryScores[category] ?? 0) + 2;
      }
    }

    String preferredCategory = '';

    if (categoryScores.isNotEmpty) {
      preferredCategory = categoryScores.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    final recommendations = products.where((product) {
      final category = product['category'].toString().trim();

      return product['favorite'] != true &&
          (product['cartCount'] as int) == 0 &&
          (preferredCategory.isEmpty ||
              category.toLowerCase() == preferredCategory.toLowerCase());
    }).toList();

    return recommendations.take(6).toList();
  }

  List<Map<String, dynamic>> get filteredProducts {
    List<Map<String, dynamic>> result = List.from(products);

    if (selectedIndex == 1) {
      result = result.where((p) => p['favorite'] == true).toList();
    } else if (selectedIndex == 2) {
      result = result.where((p) => (p['cartCount'] as int) > 0).toList();
    }

    if (selectedIndex == 0) {
      if (selectedCategory != 'All') {
        result = result.where((p) {
          final category = p['category'].toString().toLowerCase().trim();
          final selected = selectedCategory.toLowerCase().trim();

          if (selected == 'women') {
            return category == 'women' ||
                category == "women's" ||
                category == 'womens';
          }

          if (selected == 'men') {
            return category == 'men' ||
                category == "men's" ||
                category == 'mens';
          }

          return category == selected;
        }).toList();
      }

      final query = searchQuery.trim().toLowerCase();

      if (query.isNotEmpty) {
        result = result.where((p) {
          final name = p['name'].toString().toLowerCase();
          final category = p['category'].toString().toLowerCase();
          final description = p['description'].toString().toLowerCase();

          return name.contains(query) ||
              category.contains(query) ||
              description.contains(query);
        }).toList();
      }

      switch (selectedSort) {
        case 'Price: Low to High':
          result.sort((a, b) =>
              (a['price'] as num).compareTo(b['price'] as num));
          break;

        case 'Price: High to Low':
          result.sort((a, b) =>
              (b['price'] as num).compareTo(a['price'] as num));
          break;

        case 'Name: A to Z':
          result.sort((a, b) => a['name'].toString().toLowerCase()
              .compareTo(b['name'].toString().toLowerCase()));
          break;

        case 'Name: Z to A':
          result.sort((a, b) => b['name'].toString().toLowerCase()
              .compareTo(a['name'].toString().toLowerCase()));
          break;
      }
    }

    return result;
  }

  Widget buildRecommendedCard(Map<String, dynamic> product) {
    return GestureDetector(
      onTap: () => openProductDetails(product),
      child: Container(
        width: 145,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: productImage(
                product['image'].toString(),
                height: 105,
                width: 145,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['name'].toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${product['price']}',
                    style: const TextStyle(
                      color: Colors.pink,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Recommended for you',
                    style: TextStyle(color: Colors.green, fontSize: 9),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildProductCard(
    Map<String, dynamic> product,
    int originalIndex,
    int gridColumns,
  ) {
    final quantity = product['cartCount'] as int;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => openProductDetails(product),
                  child: productImage(
                    product['image'].toString(),
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => toggleFavorite(originalIndex),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Icon(
                          product['favorite']
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: product['favorite']
                              ? Colors.red
                              : Colors.black87,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    product['name'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: gridColumns >= 4 ? 12 : 13,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '₹${product['price']}',
                          style: const TextStyle(
                            color: Colors.pink,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.star,
                        color: Colors.amber,
                        size: 14,
                      ),
                      const Text(
                        '4.5',
                        style: TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  if (selectedIndex == 2)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () =>
                              changeQuantity(originalIndex, -1),
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 19,
                          ),
                        ),
                        Text(
                          '$quantity',
                          style: const TextStyle(fontSize: 12),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () =>
                              changeQuantity(originalIndex, 1),
                          icon: const Icon(
                            Icons.add_circle_outline,
                            size: 19,
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 31,
                      child: ElevatedButton(
                        onPressed: () => addToCart(originalIndex),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.pink,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 31),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        child: const Text(
                          'Add to Cart',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    catalogSubscription?.cancel();
    userProductsSubscription?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    final gridColumns = screenWidth >= 1100
        ? 4
        : screenWidth >= 700
            ? 3
            : 2;

    final cardAspectRatio = screenWidth >= 1100
        ? 0.82
        : screenWidth >= 700
            ? 0.72
            : 0.66;

    final cartProducts =
        products.where((p) => (p['cartCount'] as int) > 0).toList();

    final displayedProducts = filteredProducts;
    final recommendations = recommendedProducts;

    final total = cartProducts.fold<double>(
      0,
      (sum, p) =>
          sum + (p['price'] as double) * (p['cartCount'] as int),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 1,
        title: const Text(
          'STYLEKART',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Fashion Assistant',
            onPressed: openChatbot,
            icon: const Icon(Icons.smart_toy_outlined),
          ),
          IconButton(
            tooltip: 'Admin Dashboard',
            onPressed: openAdminDashboard,
            icon: const Icon(Icons.admin_panel_settings),
          ),
          IconButton(
            tooltip: 'My Orders',
            onPressed: openOrders,
            icon: const Icon(Icons.receipt_long),
          ),
          IconButton(
            tooltip: 'Wishlist',
            onPressed: () => setState(() => selectedIndex = 1),
            icon: const Icon(Icons.favorite_border),
          ),
          IconButton(
            tooltip: 'Cart',
            onPressed: () => setState(() => selectedIndex = 2),
            icon: const Icon(Icons.shopping_cart_outlined),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.pink),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth >= 1100 ? 28 : 12,
                vertical: 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedIndex == 1
                        ? 'My Wishlist ❤️'
                        : selectedIndex == 2
                            ? 'My Shopping Cart 🛒'
                            : 'Welcome to StyleKart!',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    selectedIndex == 1
                        ? 'Your favourite products'
                        : selectedIndex == 2
                            ? 'Your selected products'
                            : 'Discover your favourite fashion styles',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                    ),
                  ),
                  if (selectedIndex == 0) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: searchController,
                      onChanged: (value) {
                        setState(() {
                          searchQuery = value.toLowerCase().trim();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search for products, brands and more',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  searchController.clear();
                                  setState(() => searchQuery = '');
                                },
                                icon: const Icon(Icons.clear),
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF252545),
                            Color(0xFF5555A5),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NEW COLLECTION',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              letterSpacing: 1.2,
                            ),
                          ),
                          SizedBox(height: 7),
                          Text(
                            'Upgrade Your Style',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Discover the latest fashion trends',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Shop By Category',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 5,
                      children: categories.map((category) {
                        return ChoiceChip(
                          label: Text(
                            category,
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected: selectedCategory == category,
                          selectedColor: Colors.pink.shade100,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) {
                            setState(() => selectedCategory = category);
                          },
                        );
                      }).toList(),
                    ),
                    if (searchQuery.isEmpty &&
                        selectedCategory == 'All' &&
                        recommendations.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Row(
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Colors.pink,
                            size: 20,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Recommended For You',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Picked based on your shopping interests',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 190,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: recommendations.length,
                          itemBuilder: (context, index) {
                            return buildRecommendedCard(
                              recommendations[index],
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'All Products',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DropdownButton<String>(
                          value: selectedSort,
                          underline: const SizedBox(),
                          icon: const Icon(Icons.sort),
                          items: sortOptions.map((option) {
                            return DropdownMenuItem<String>(
                              value: option,
                              child: Text(
                                option,
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => selectedSort = value);
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (displayedProducts.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(25),
                        child: Text(
                          selectedIndex == 1
                              ? 'No favourite products yet ❤️'
                              : selectedIndex == 2
                                  ? 'Your cart is empty 🛒'
                                  : searchQuery.isNotEmpty ||
                                          selectedCategory != 'All'
                                      ? 'No matching products found.'
                                      : 'No products available. Admin can add products from Product Management.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: displayedProducts.length,
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: gridColumns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 14,
                        childAspectRatio: cardAspectRatio,
                      ),
                      itemBuilder: (context, index) {
                        final product = displayedProducts[index];
                        final originalIndex = products.indexOf(product);

                        return buildProductCard(
                          product,
                          originalIndex,
                          gridColumns,
                        );
                      },
                    ),
                  if (selectedIndex == 2 && cartProducts.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Divider(),
                    Text(
                      'Total Amount: ₹${total.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 13),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: goToCheckout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.pink,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('PROCEED TO CHECKOUT'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        currentIndex: selectedIndex,
        selectedItemColor: Colors.pink,
        unselectedItemColor: Colors.grey,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        onTap: (index) {
          if (index == 3) {
            openProfile();
            return;
          }

          setState(() => selectedIndex = index);
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border),
            label: 'Wishlist',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart_outlined),
            label: 'Cart',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
