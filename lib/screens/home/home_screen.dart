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
  static const Color primaryColor = Color(0xFF20243A);
  static const Color accentColor = Color(0xFFE85D75);
  static const Color backgroundColor = Color(0xFFF6F7FB);
  static const Color textColor = Color(0xFF242638);
  static const Color secondaryText = Color(0xFF777B8C);

  static const int pageSize = 30;

  int selectedIndex = 0;
  int catalogRequestId = 0;

  bool isLoading = true;
  bool isLoadingMore = false;
  bool authenticationRequired = false;
  bool hasMoreProducts = false;

  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> catalogProducts = [];

  Map<String, Map<String, dynamic>> savedProducts = {};

  QueryDocumentSnapshot<Map<String, dynamic>>? lastCatalogDocument;

  final TextEditingController searchController =
      TextEditingController();

  String searchQuery = '';
  String selectedCategory = 'All';
  String selectedSort = 'Default';

  String? catalogError;
  String? userProductsError;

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

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  // CATEGORY VALUES IN FIRESTORE

  List<String> categoryValues(String category) {
    switch (category) {
      case 'Men':
        return ['Men', 'men', "Men's", 'Mens', 'mens'];

      case 'Women':
        return ['Women', 'women', "Women's", 'Womens', 'womens'];

      case 'Shoes':
        return [
          'Shoes',
          'shoes',
          'Footwear',
          'footwear',
          'Sneakers',
          'sneakers',
        ];

      case 'Accessories':
        return [
          'Accessories',
          'accessories',
          'Accessory',
          'accessory',
        ];

      default:
        return [];
    }
  }

  // LOAD USER PRODUCTS AND FIRST CATALOG PAGE

  Future<void> loadProducts() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        authenticationRequired = true;
      });
      return;
    }

    setState(() {
      isLoading = true;
      authenticationRequired = false;
      catalogError = null;
      userProductsError = null;
    });

    try {
      final userSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('products')
          .get();

      savedProducts = {};

      for (final doc in userSnapshot.docs) {
        savedProducts[doc.id] = doc.data();
      }
    } catch (e) {
      userProductsError = e.toString();
      debugPrint('User products error: $e');
    }

    if (!mounted) return;

    await loadCatalogPage(reset: true);
  }

  // LOAD CATALOG PAGE
  // Only 30 products are fetched in each request.

  Future<void> loadCatalogPage({bool reset = false}) async {
    final requestId = ++catalogRequestId;

    if (reset) {
      setState(() {
        isLoading = true;
        isLoadingMore = false;
        catalogError = null;
        catalogProducts = [];
        products = [];
        lastCatalogDocument = null;
        hasMoreProducts = false;
      });
    } else {
      if (isLoadingMore || !hasMoreProducts) return;

      setState(() {
        isLoadingMore = true;
        catalogError = null;
      });
    }

    try {
      Query<Map<String, dynamic>> query =
          FirebaseFirestore.instance.collection('store_products');

      if (selectedCategory != 'All') {
        query = query.where(
          'category',
          whereIn: categoryValues(selectedCategory),
        );
      }

      if (!reset && lastCatalogDocument != null) {
        query = query.startAfterDocument(lastCatalogDocument!);
      }

      final snapshot = await query.limit(pageSize).get();

      if (!mounted || requestId != catalogRequestId) return;

      final newProducts = snapshot.docs.map((doc) {
        final data = doc.data();

        final rawPrice = data['price'];

        final price = rawPrice is num
            ? rawPrice.toDouble()
            : double.tryParse(rawPrice?.toString() ?? '') ?? 0.0;

        return <String, dynamic>{
          '_id': doc.id,
          'name': data['name']?.toString() ?? 'Product',
          'price': price,
          'image': data['image']?.toString() ?? '',
          'description': data['description']?.toString() ?? '',
          'category': data['category']?.toString() ?? '',
        };
      }).toList();

      if (snapshot.docs.isNotEmpty) {
        lastCatalogDocument = snapshot.docs.last;
      }

      catalogProducts = reset
          ? newProducts
          : [...catalogProducts, ...newProducts];

      hasMoreProducts = snapshot.docs.length == pageSize;

      rebuildProducts();

      setState(() {
        isLoading = false;
        isLoadingMore = false;
      });

      debugPrint(
        'Loaded ${newProducts.length} products. '
        'Total loaded: ${catalogProducts.length}',
      );
    } catch (e) {
      debugPrint('Catalog loading error: $e');

      if (!mounted || requestId != catalogRequestId) return;

      setState(() {
        catalogError = e.toString();
        isLoading = false;
        isLoadingMore = false;
        hasMoreProducts = false;
      });
    }
  }

  // REBUILD PRODUCT DATA

  void rebuildProducts() {
    final updatedProducts = catalogProducts.map((product) {
      final id = product['_id'].toString();
      final saved = savedProducts[id] ?? {};

      final savedCount = saved['cartCount'] is num
          ? (saved['cartCount'] as num)
              .toInt()
              .clamp(0, 999)
              .toInt()
          : 0;

      return <String, dynamic>{
        ...product,
        'favorite': saved['favorite'] == true,
        'cartCount': savedCount,
      };
    }).toList();

    products = updatedProducts;
  }

  String productId(Map<String, dynamic> product) {
    return product['_id'].toString();
  }

  // SAVE PRODUCT

  Future<bool> saveProduct(
    Map<String, dynamic> product,
  ) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      showMessage('Please login first.');
      return false;
    }

    try {
      final id = productId(product);

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('products')
          .doc(id)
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

      savedProducts[id] = {
        ...?savedProducts[id],
        'favorite': product['favorite'],
        'cartCount': product['cartCount'],
      };

      return true;
    } catch (e) {
      debugPrint('Save error: $e');
      showMessage('Unable to save changes. Please try again.');
      return false;
    }
  }

  // MESSAGE

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // PRODUCT ACTIONS

  Future<void> toggleFavorite(int index) async {
    if (index < 0 || index >= products.length) return;

    final product = products[index];
    final oldValue = product['favorite'] == true;

    setState(() {
      product['favorite'] = !oldValue;
    });

    final success = await saveProduct(product);

    if (!mounted) return;

    if (!success) {
      setState(() {
        product['favorite'] = oldValue;
      });
      return;
    }

    showMessage(
      oldValue ? 'Removed from Wishlist' : 'Added to Wishlist',
    );
  }

  Future<void> addToCart(int index) async {
    if (index < 0 || index >= products.length) return;

    final product = products[index];
    final oldCount = (product['cartCount'] as num).toInt();

    if (oldCount >= 999) {
      showMessage('Maximum cart quantity reached.');
      return;
    }

    setState(() {
      product['cartCount'] = oldCount + 1;
    });

    final success = await saveProduct(product);

    if (!mounted) return;

    if (!success) {
      setState(() {
        product['cartCount'] = oldCount;
      });
      return;
    }

    showMessage('Product added to cart');
  }

  Future<void> changeQuantity(int index, int change) async {
    if (index < 0 || index >= products.length) return;

    final product = products[index];
    final oldCount = (product['cartCount'] as num).toInt();

    final newCount = (oldCount + change).clamp(0, 999).toInt();

    if (newCount == oldCount) return;

    setState(() {
      product['cartCount'] = newCount;
    });

    final success = await saveProduct(product);

    if (!success && mounted) {
      setState(() {
        product['cartCount'] = oldCount;
      });
    }
  }

  // NAVIGATION

  void openScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void goToCheckout() => openScreen(const CheckoutScreen());

  void openOrders() => openScreen(const OrdersScreen());

  void openProfile() => openScreen(const ProfileScreen());

  void openAdminDashboard() => openScreen(const AdminDashboard());

  void openChatbot() => openScreen(const ChatbotScreen());

  void openProductDetails(Map<String, dynamic> product) {
    openScreen(ProductDetailsScreen(product: product));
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

  // IMAGE DISPLAY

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
          cacheWidth: 500,
          filterQuality: FilterQuality.low,
          errorBuilder: (_, __, ___) => imagePlaceholder(width, height),
        );
      } catch (_) {
        return imagePlaceholder(width, height);
      }
    }

    if (image.startsWith('https://') ||
        image.startsWith('http://')) {
      return Image.network(
        image,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: 500,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => imagePlaceholder(width, height),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;

          return Container(
            width: width,
            height: height,
            color: const Color(0xFFF0F1F5),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accentColor,
              ),
            ),
          );
        },
      );
    }

    return imagePlaceholder(width, height);
  }

  Widget imagePlaceholder(double? width, double? height) {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFF0F1F5),
      alignment: Alignment.center,
      child: const Icon(
        Icons.shopping_bag_outlined,
        size: 38,
        color: Color(0xFFB0B3C0),
      ),
    );
  }

  // COUNTS

  int get wishlistCount {
    return products.where((p) => p['favorite'] == true).length;
  }

  int get cartItemCount {
    return products.fold<int>(
      0,
      (count, product) =>
          count + (product['cartCount'] as int),
    );
  }

  List<Map<String, dynamic>> get cartProducts {
    return products
        .where((p) => (p['cartCount'] as int) > 0)
        .toList();
  }

  double get cartTotal {
    return cartProducts.fold<double>(
      0,
      (total, product) {
        return total +
            (product['price'] as double) *
                (product['cartCount'] as int);
      },
    );
  }

  String formatPrice(num price) {
    return '₹${price.toStringAsFixed(0)}';
  }

  // RECOMMENDATIONS

  List<Map<String, dynamic>> get recommendedProducts {
    if (products.isEmpty) return [];

    final Map<String, int> scores = {};

    for (final product in products) {
      final category = product['category'].toString().trim();

      if (category.isEmpty) continue;

      if (product['favorite'] == true) {
        scores[category] = (scores[category] ?? 0) + 3;
      }

      if ((product['cartCount'] as int) > 0) {
        scores[category] = (scores[category] ?? 0) + 2;
      }
    }

    if (scores.isEmpty) return [];

    final preferred = scores.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;

    return products.where((product) {
      return product['favorite'] != true &&
          (product['cartCount'] as int) == 0 &&
          product['category'].toString().toLowerCase() ==
              preferred.toLowerCase();
    }).take(8).toList();
  }

  // FILTER AND SEARCH

  List<Map<String, dynamic>> get filteredProducts {
    List<Map<String, dynamic>> result = List.from(products);

    if (selectedIndex == 1) {
      result = result.where((p) => p['favorite'] == true).toList();
    } else if (selectedIndex == 2) {
      result = result
          .where((p) => (p['cartCount'] as int) > 0)
          .toList();
    }

    if (selectedIndex == 0) {
      final query = searchQuery.trim().toLowerCase();

      if (query.isNotEmpty) {
        result = result.where((product) {
          return product['name'].toString().toLowerCase().contains(query) ||
              product['category']
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
              product['description']
                  .toString()
                  .toLowerCase()
                  .contains(query);
        }).toList();
      }

      switch (selectedSort) {
        case 'Price: Low to High':
          result.sort(
            (a, b) => (a['price'] as num).compareTo(b['price'] as num),
          );
          break;

        case 'Price: High to Low':
          result.sort(
            (a, b) => (b['price'] as num).compareTo(a['price'] as num),
          );
          break;

        case 'Name: A to Z':
          result.sort(
            (a, b) => a['name']
                .toString()
                .toLowerCase()
                .compareTo(b['name'].toString().toLowerCase()),
          );
          break;

        case 'Name: Z to A':
          result.sort(
            (a, b) => b['name']
                .toString()
                .toLowerCase()
                .compareTo(a['name'].toString().toLowerCase()),
          );
          break;
      }
    }

    return result;
  }

  // CATEGORY ICONS

  IconData categoryIcon(String category) {
    switch (category) {
      case 'Men':
        return Icons.person_outline;
      case 'Women':
        return Icons.face_3_outlined;
      case 'Shoes':
        return Icons.directions_walk_outlined;
      case 'Accessories':
        return Icons.watch_outlined;
      default:
        return Icons.grid_view_rounded;
    }
  }

  // CATEGORY SECTION

  Widget buildCategorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionHeading('Shop by Category'),
        const SizedBox(height: 15),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((category) {
              final selected = selectedCategory == category;

              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    categoryIcon(category),
                    size: 18,
                    color: selected ? Colors.white : primaryColor,
                  ),
                  label: Text(category),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  backgroundColor: Colors.white,
                  selectedColor: primaryColor,
                  side: BorderSide(
                    color: selected
                        ? primaryColor
                        : const Color(0xFFE7E8ED),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 9,
                  ),
                  onSelected: (_) {
                    if (selectedCategory == category) return;

                    setState(() {
                      selectedCategory = category;
                      searchQuery = '';
                      searchController.clear();
                    });

                    loadCatalogPage(reset: true);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // SECTION HEADING

  Widget sectionHeading(
    String title, {
    String? subtitle,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: textColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  // SEARCH BAR

  Widget buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE8E9EF)),
      ),
      child: TextField(
        controller: searchController,
        onChanged: (value) {
          setState(() {
            searchQuery = value.trim().toLowerCase();
          });
        },
        decoration: InputDecoration(
          hintText: 'Search products, styles and more...',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: secondaryText,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: primaryColor,
          ),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    searchController.clear();
                    setState(() {
                      searchQuery = '';
                    });
                  },
                  icon: const Icon(Icons.close),
                )
              : const Icon(
                  Icons.tune_rounded,
                  color: secondaryText,
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  // HERO BANNER

  Widget buildHeroBanner(double screenWidth) {
    return Container(
      width: double.infinity,
      height: screenWidth < 400 ? 190 : 205,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF242840),
            Color(0xFF41466D),
            Color(0xFF8B5478),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(23),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -35,
            top: -55,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(21),
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'STYLEKART COLLECTION',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Your Style.\nYour Choice.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Discover fashion that matches you.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 33,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              selectedCategory = 'All';
                              searchQuery = '';
                              searchController.clear();
                            });
                            loadCatalogPage(reset: true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: primaryColor,
                            elevation: 0,
                          ),
                          child: const Text(
                            'Explore Collection',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Expanded(
                  flex: 4,
                  child: Center(
                    child: Icon(
                      Icons.checkroom_rounded,
                      color: Colors.white,
                      size: 76,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // RECOMMENDED CARD

  Widget buildRecommendedCard(Map<String, dynamic> product) {
    return Container(
      width: 165,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9EAF0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProductDetails(product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 125,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  productImage(product['image'].toString()),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          final index = products.indexWhere(
                            (p) => productId(p) == productId(product),
                          );
                          if (index >= 0) toggleFavorite(index);
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(7),
                          child: Icon(
                            Icons.favorite_border,
                            color: accentColor,
                            size: 17,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['category'].toString(),
                    style: const TextStyle(
                      color: secondaryText,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product['name'].toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    formatPrice(product['price'] as num),
                    style: const TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // RECOMMENDATIONS

  Widget buildRecommendations() {
    final recommendations = recommendedProducts;

    if (recommendations.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionHeading(
          'Picked For You',
          subtitle: 'Based on the categories you save and shop',
          trailing: const Icon(
            Icons.auto_awesome_rounded,
            color: accentColor,
          ),
        ),
        const SizedBox(height: 13),
        SizedBox(
          height: 205,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: recommendations.length,
            itemBuilder: (context, index) {
              return buildRecommendedCard(recommendations[index]);
            },
          ),
        ),
      ],
    );
  }

  // PRODUCT CARD

  Widget buildProductCard(
    Map<String, dynamic> product,
    int originalIndex,
    bool isCart,
  ) {
    final quantity = (product['cartCount'] as num).toInt();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8E9EF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => openProductDetails(product),
                  child: productImage(product['image'].toString()),
                ),
                Positioned(
                  top: 9,
                  right: 9,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (originalIndex >= 0) {
                          toggleFavorite(originalIndex);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          product['favorite'] == true
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: product['favorite'] == true
                              ? accentColor
                              : primaryColor,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 9,
                  left: 9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      product['category'].toString(),
                      style: const TextStyle(
                        color: primaryColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => openProductDetails(product),
                    child: Text(
                      product['name'].toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: textColor,
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatPrice(product['price'] as num),
                    style: const TextStyle(
                      color: primaryColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (isCart)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 30,
                            minHeight: 30,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            changeQuantity(originalIndex, -1);
                          },
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 21,
                          ),
                        ),
                        Text(
                          '$quantity',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 30,
                            minHeight: 30,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            changeQuantity(originalIndex, 1);
                          },
                          icon: const Icon(
                            Icons.add_circle_outline,
                            size: 21,
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      height: 32,
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          if (originalIndex >= 0) {
                            addToCart(originalIndex);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'ADD TO CART',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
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

  // SORT

  Widget buildSortSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE7E8ED)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedSort,
          icon: const Icon(Icons.keyboard_arrow_down, size: 18),
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          style: const TextStyle(
            color: textColor,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
          items: sortOptions.map((option) {
            return DropdownMenuItem<String>(
              value: option,
              child: Text(option),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                selectedSort = value;
              });
            }
          },
        ),
      ),
    );
  }

  // PRODUCT GRID AND LOAD MORE

  Widget buildProductGrid(double screenWidth) {
    final displayedProducts = filteredProducts;

    if (displayedProducts.isEmpty) {
      String message;

      if (selectedIndex == 1) {
        message = 'Your wishlist is empty.';
      } else if (selectedIndex == 2) {
        message = 'Your shopping cart is empty.';
      } else if (catalogError != null) {
        message = 'Unable to load products. Please try again.';
      } else if (searchQuery.isNotEmpty ||
          selectedCategory != 'All') {
        message = 'No matching products found.';
      } else {
        message = 'No products available yet.';
      }

      return Column(
        children: [
          buildEmptyState(message),
          if (catalogError != null && selectedIndex == 0)
            OutlinedButton.icon(
              onPressed: () => loadCatalogPage(reset: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
        ],
      );
    }

    final columns = screenWidth >= 1200
        ? 5
        : screenWidth >= 850
            ? 4
            : screenWidth >= 600
                ? 3
                : 2;

    final ratio = screenWidth < 600
        ? 0.64
        : screenWidth < 900
            ? 0.73
            : 0.80;

    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: displayedProducts.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 13,
            mainAxisSpacing: 15,
            childAspectRatio: ratio,
          ),
          itemBuilder: (context, index) {
            final product = displayedProducts[index];

            final originalIndex = products.indexWhere(
              (p) => productId(p) == productId(product),
            );

            return buildProductCard(
              product,
              originalIndex,
              selectedIndex == 2,
            );
          },
        ),
        if (selectedIndex == 0 && hasMoreProducts) ...[
          const SizedBox(height: 22),
          SizedBox(
            width: 190,
            height: 44,
            child: OutlinedButton(
              onPressed: isLoadingMore
                  ? null
                  : () => loadCatalogPage(reset: false),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                side: const BorderSide(color: primaryColor),
              ),
              child: isLoadingMore
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'LOAD MORE PRODUCTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
        if (selectedIndex == 0 && catalogError != null) ...[
          const SizedBox(height: 12),
          Text(
            'Could not load more products.',
            style: const TextStyle(
              color: secondaryText,
              fontSize: 12,
            ),
          ),
          TextButton(
            onPressed: () => loadCatalogPage(reset: false),
            child: const Text('Try again'),
          ),
        ],
      ],
    );
  }

  // EMPTY STATE

  Widget buildEmptyState(String message) {
    final icon = selectedIndex == 1
        ? Icons.favorite_border
        : selectedIndex == 2
            ? Icons.shopping_cart_outlined
            : Icons.inventory_2_outlined;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 45,
        horizontal: 20,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              color: Color(0xFFEEEFF5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 42,
              color: secondaryText,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          if (selectedIndex != 0) ...[
            const SizedBox(height: 15),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  selectedIndex = 0;
                });
              },
              child: const Text('Continue Shopping'),
            ),
          ],
        ],
      ),
    );
  }

  // CART SUMMARY

  Widget buildCartSummary() {
    if (selectedIndex != 2 || cartProducts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 23),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE7E8ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PRICE DETAILS',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total quantity',
                style: TextStyle(color: secondaryText),
              ),
              Text(
                '$cartItemCount item(s)',
                style: const TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total amount',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatPrice(cartTotal),
                style: const TextStyle(
                  color: accentColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: ElevatedButton(
              onPressed: goToCheckout,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'PROCEED TO CHECKOUT',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                  SizedBox(width: 9),
                  Icon(Icons.arrow_forward_rounded, size: 19),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // HOME CONTENT

  Widget buildHomeContent(double screenWidth) {
    final user = FirebaseAuth.instance.currentUser;

    String name = user?.displayName?.trim() ?? '';

    if (name.isEmpty) {
      final email = user?.email ?? '';
      name = email.contains('@')
          ? email.split('@').first
          : 'Fashion Lover';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hello, $name 👋',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: textColor,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Discover your next favourite look.',
          style: TextStyle(
            color: secondaryText,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 19),
        buildSearchBar(),
        const SizedBox(height: 21),
        buildHeroBanner(screenWidth),
        const SizedBox(height: 25),
        buildCategorySection(),
        const SizedBox(height: 25),
        buildRecommendations(),
        const SizedBox(height: 25),
        buildProductSection(screenWidth),
      ],
    );
  }

  // PRODUCT SECTION

  Widget buildProductSection(double screenWidth) {
    final title = selectedIndex == 1
        ? 'My Wishlist'
        : selectedIndex == 2
            ? 'My Shopping Cart'
            : selectedCategory == 'All'
                ? 'Explore Products'
                : '$selectedCategory Collection';

    final count = filteredProducts.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$count product(s) loaded',
                    style: const TextStyle(
                      color: secondaryText,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (selectedIndex == 0) buildSortSelector(),
          ],
        ),
        const SizedBox(height: 15),
        buildProductGrid(screenWidth),
        buildCartSummary(),
      ],
    );
  }

  // APP BAR

  PreferredSizeWidget buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: primaryColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 70,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: primaryColor,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.shopping_bag_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STYLEKART',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  letterSpacing: 1.1,
                ),
              ),
              Text(
                'FASHION STORE',
                style: TextStyle(
                  color: secondaryText,
                  fontSize: 8,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Fashion Assistant',
          onPressed: openChatbot,
          icon: const Icon(
            Icons.smart_toy_outlined,
            color: primaryColor,
          ),
        ),
        IconButton(
          tooltip: 'My Orders',
          onPressed: openOrders,
          icon: const Icon(
            Icons.receipt_long_outlined,
            color: primaryColor,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert, color: primaryColor),
          onSelected: (value) {
            if (value == 'admin') {
              openAdminDashboard();
            } else if (value == 'profile') {
              openProfile();
            } else if (value == 'logout') {
              logout();
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: 'admin',
              child: Row(
                children: [
                  Icon(Icons.admin_panel_settings_outlined),
                  SizedBox(width: 10),
                  Text('Admin Dashboard'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(Icons.person_outline),
                  SizedBox(width: 10),
                  Text('My Profile'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, color: accentColor),
                  SizedBox(width: 10),
                  Text('Logout'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 5),
      ],
    );
  }

  // BOTTOM NAVIGATION

  Widget buildNavigationIcon(IconData icon, int count) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        if (count > 0)
          Positioned(
            right: -10,
            top: -7,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 2,
              ),
              decoration: const BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(
                minWidth: 17,
                minHeight: 17,
              ),
              child: Center(
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget buildBottomNavigation() {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      elevation: 12,
      currentIndex: selectedIndex,
      selectedItemColor: accentColor,
      unselectedItemColor: secondaryText,
      selectedFontSize: 11,
      unselectedFontSize: 10,
      iconSize: 22,
      showSelectedLabels: true,
      showUnselectedLabels: true,
      onTap: (index) {
        if (index == 3) {
          openProfile();
          return;
        }

        setState(() {
          selectedIndex = index;
        });
      },
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: buildNavigationIcon(
            Icons.favorite_border,
            wishlistCount,
          ),
          activeIcon: buildNavigationIcon(
            Icons.favorite,
            wishlistCount,
          ),
          label: 'Wishlist',
        ),
        BottomNavigationBarItem(
          icon: buildNavigationIcon(
            Icons.shopping_cart_outlined,
            cartItemCount,
          ),
          activeIcon: buildNavigationIcon(
            Icons.shopping_cart,
            cartItemCount,
          ),
          label: 'Cart',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          activeIcon: Icon(Icons.person_rounded),
          label: 'Profile',
        ),
      ],
    );
  }

  // DISPOSE

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // MAIN BUILD

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: buildAppBar(),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: accentColor,
              ),
            )
          : authenticationRequired
              ? buildEmptyState('Please login to access StyleKart.')
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        screenWidth >= 900 ? 25 : 15,
                        20,
                        screenWidth >= 900 ? 25 : 15,
                        35,
                      ),
                      child: selectedIndex == 0
                          ? buildHomeContent(screenWidth)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  selectedIndex == 1
                                      ? 'Your Wishlist ❤️'
                                      : 'Your Shopping Cart 🛒',
                                  style: const TextStyle(
                                    color: textColor,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  selectedIndex == 1
                                      ? 'Your saved favourite products.'
                                      : 'Review your selected products.',
                                  style: const TextStyle(
                                    color: secondaryText,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 23),
                                buildProductSection(screenWidth),
                              ],
                            ),
                    ),
                  ),
                ),
      bottomNavigationBar: buildBottomNavigation(),
    );
  }
}