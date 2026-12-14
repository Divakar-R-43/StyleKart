
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProductDetailsScreen extends StatefulWidget {
  final Map<String, dynamic>? product;

  const ProductDetailsScreen({
    super.key,
    this.product,
  });

  @override
  State<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int selectedRating = 5;
  bool isSubmitting = false;
  bool isAddingToCart = false;

  final TextEditingController reviewController =
      TextEditingController();

  String get productId =>
      widget.product?['_id']?.toString() ?? '';

  CollectionReference get reviewsCollection =>
      FirebaseFirestore.instance
          .collection('store_products')
          .doc(productId)
          .collection('reviews');

  // PRODUCT IMAGE - URL AND BASE64 SUPPORT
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
              const Icon(Icons.image_not_supported, size: 50),
        );
      } catch (_) {
        return const Icon(Icons.image_not_supported, size: 50);
      }
    }

    if (image.startsWith('http')) {
      return Image.network(
        image,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.image_not_supported, size: 50),
      );
    }

    return Container(
      width: width,
      height: height,
      color: Colors.grey.shade100,
      child: const Center(
        child: Icon(Icons.shopping_bag_outlined, size: 55),
      ),
    );
  }

  // ADD TO CART
  Future<void> addToCart() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first')),
      );
      return;
    }

    if (productId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product ID missing')),
      );
      return;
    }

    setState(() => isAddingToCart = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('products')
          .doc(productId)
          .set({
        'name': widget.product?['name'] ?? 'Product',
        'price': widget.product?['price'] ?? 0,
        'image': widget.product?['image'] ?? '',
        'description': widget.product?['description'] ?? '',
        'category': widget.product?['category'] ?? '',
        'cartCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Product added to cart successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to add to cart: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isAddingToCart = false);
      }
    }
  }

  // SUBMIT REVIEW
  Future<void> submitReview() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first')),
      );
      return;
    }

    if (productId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product ID missing')),
      );
      return;
    }

    final reviewText = reviewController.text.trim();

    if (reviewText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a review')),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      await reviewsCollection.doc(user.uid).set({
        'userId': user.uid,
        'userName': user.displayName ??
            user.email?.split('@').first ??
            'Customer',
        'rating': selectedRating,
        'review': reviewText,
        'createdAt': FieldValue.serverTimestamp(),
      });

      reviewController.clear();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Review submitted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Review failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  Widget buildStars(int rating, {double size = 22}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return Icon(
          index < rating ? Icons.star : Icons.star_border,
          color: Colors.amber,
          size: size,
        );
      }),
    );
  }

  Widget detailHeading(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  void dispose() {
    reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.product?['name']?.toString() ?? 'Product';
    final image = widget.product?['image']?.toString() ?? '';
    final priceValue = widget.product?['price'];
    final price = priceValue is num
        ? priceValue.toStringAsFixed(0)
        : priceValue?.toString() ?? '0';
    final description =
        widget.product?['description']?.toString() ??
            'No description available.';
    final category =
        widget.product?['category']?.toString() ?? 'Fashion';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),

      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        title: const Text(
          'Product Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('StyleKart Product Details'),
                ),
              );
            },
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),

      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PRODUCT IMAGE
            Container(
              width: double.infinity,
              height: 380,
              color: Colors.white,
              child: Hero(
                tag: 'product_${productId}_details',
                child: productImage(
                  image,
                  width: double.infinity,
                  height: 380,
                  fit: BoxFit.contain,
                ),
              ),
            ),

            const SizedBox(height: 10),

            // PRODUCT INFORMATION
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 9),

                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Text(
                        '₹$price',
                        style: const TextStyle(
                          color: Colors.pink,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Inclusive of all taxes',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Row(
                    children: [
                      const Icon(
                        Icons.local_shipping_outlined,
                        color: Colors.green,
                        size: 20,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'Delivery available',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 12),

                  detailHeading('Product Description'),

                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.pink.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          color: Colors.pink,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Quality fashion products from StyleKart',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // RATINGS AND REVIEWS
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  detailHeading('Ratings & Reviews ⭐'),

                  StreamBuilder<QuerySnapshot>(
                    stream: reviewsCollection.snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text(
                          'Unable to load reviews.',
                        );
                      }

                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }

                      final docs = snapshot.data!.docs;

                      double averageRating = 0;

                      if (docs.isNotEmpty) {
                        final totalRating = docs.fold<int>(
                          0,
                          (sum, doc) {
                            final data =
                                doc.data() as Map<String, dynamic>;
                            final rating = data['rating'];

                            return sum +
                                (rating is num
                                    ? rating.toInt()
                                    : 0);
                          },
                        );

                        averageRating = totalRating / docs.length;
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                averageRating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  buildStars(
                                    averageRating.round(),
                                    size: 22,
                                  ),
                                  Text(
                                    '${docs.length} customer reviews',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 25),
                          const Divider(),
                          const SizedBox(height: 15),

                          detailHeading('Write Your Review'),

                          const Text(
                            'Select your rating',
                            style: TextStyle(fontSize: 13),
                          ),

                          const SizedBox(height: 5),

                          Row(
                            children: List.generate(5, (index) {
                              return IconButton(
                                onPressed: () {
                                  setState(() {
                                    selectedRating = index + 1;
                                  });
                                },
                                icon: Icon(
                                  index < selectedRating
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: Colors.amber,
                                  size: 30,
                                ),
                              );
                            }),
                          ),

                          TextField(
                            controller: reviewController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: 'Write your experience...',
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed:
                                  isSubmitting ? null : submitReview,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.pink,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: isSubmitting
                                  ? const CircularProgressIndicator(
                                      color: Colors.white,
                                    )
                                  : const Text(
                                      'SUBMIT REVIEW',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),

                          const SizedBox(height: 25),
                          const Divider(),
                          const SizedBox(height: 15),

                          detailHeading('Customer Reviews'),

                          if (docs.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 15),
                              child: Text(
                                'No reviews yet. Be the first to review!',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          else
                            ...docs.map((doc) {
                              final data =
                                  doc.data() as Map<String, dynamic>;

                              final rating = data['rating'] is num
                                  ? (data['rating'] as num).toInt()
                                  : 0;

                              return Card(
                                elevation: 1,
                                color: Colors.white,
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const CircleAvatar(
                                            backgroundColor:
                                                Color(0xFFFFE4EC),
                                            child: Icon(
                                              Icons.person,
                                              color: Colors.pink,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              data['userName']
                                                      ?.toString() ??
                                                  'Customer',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      buildStars(rating, size: 19),
                                      const SizedBox(height: 8),
                                      Text(
                                        data['review']?.toString() ?? '',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),

      // BOTTOM ADD TO CART BUTTON
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 15),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isAddingToCart ? null : addToCart,
              icon: const Icon(Icons.shopping_cart_outlined),
              label: isAddingToCart
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'ADD TO CART',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
