
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../products/product_details_screen.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController messageController =
      TextEditingController();

  final ScrollController scrollController =
      ScrollController();

  final List<Map<String, dynamic>> messages = [
    {
      'type': 'bot',
      'text':
          'Hi! Welcome to StyleKart Fashion Assistant! 👋\n\n'
          'I can suggest fashion products from our StyleKart store.\n\n'
          'Ask me about shirts, jeans, shoes, accessories and more!',
      'products': <Map<String, dynamic>>[],
    },
  ];

  bool isTyping = false;

  // Fetch products from Firebase
  Future<List<Map<String, dynamic>>> searchProducts(
      String message) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('store_products')
          .get();

      final allProducts = snapshot.docs.map((doc) {
        final data = doc.data();

        return {
          ...data,
          '_id': doc.id,
          'name': data['name'] ?? 'Product',
          'price': data['price'] ?? 0,
          'image': data['image'] ?? '',
          'description': data['description'] ?? '',
          'category': data['category'] ?? '',
          'favorite': false,
          'cartCount': 0,
        };
      }).toList();

      final text = message.toLowerCase();

      List<String> keywords = [];

      if (text.contains('black shirt')) {
        keywords = [
          'accessor',
          'watch',
          'chain',
          'sunglass',
          'shoe',
          'jeans',
        ];
      } else if (text.contains('white shirt')) {
        keywords = [
          'jeans',
          'belt',
          'watch',
          'shoe',
          'sunglass',
        ];
      } else if (text.contains('accessor')) {
        keywords = [
          'accessor',
          'watch',
          'chain',
          'bracelet',
          'bag',
          'belt',
          'sunglass',
        ];
      } else if (text.contains('t-shirt') ||
          text.contains('tshirt')) {
        keywords = [
          't-shirt',
          'tshirt',
          'jeans',
          'shoe',
          'jacket',
        ];
      } else if (text.contains('jeans')) {
        keywords = [
          'jeans',
          'shirt',
          'shoe',
          'belt',
        ];
      } else if (text.contains('shoe')) {
        keywords = [
          'shoe',
          'sneaker',
          'footwear',
          'sport',
        ];
      } else if (text.contains('women')) {
        keywords = [
          'women',
          'woman',
          'ladies',
          'kurti',
          'dress',
          'handbag',
          'top',
        ];
      } else if (text.contains('men')) {
        keywords = [
          'men',
          'man',
          'shirt',
          'trouser',
          'jeans',
          'watch',
        ];
      } else if (text.contains('gift')) {
        keywords = [
          'watch',
          'bag',
          'accessor',
          'sunglass',
        ];
      } else {
        keywords = text
            .split(RegExp(r'[^a-z0-9]+'))
            .where((word) => word.length > 2)
            .toList();
      }

      final matchedProducts = allProducts.where((product) {
        final name =
            product['name'].toString().toLowerCase();

        final category =
            product['category'].toString().toLowerCase();

        final description =
            product['description'].toString().toLowerCase();

        final searchableText =
            '$name $category $description';

        return keywords.any(
          (keyword) => searchableText.contains(keyword),
        );
      }).toList();

      // Show only matching products
      return matchedProducts.take(8).toList();
    } catch (e) {
      debugPrint('Product loading error: $e');
      return [];
    }
  }

  String getBotResponse(String message, int productCount) {
    final text = message.toLowerCase();

    if (text.contains('black shirt')) {
      return '🖤 BLACK SHIRT STYLE SUGGESTIONS\n\n'
          'Try matching your black shirt with:\n'
          '• Silver Watch\n'
          '• Silver Chain\n'
          '• Classic Sunglasses\n'
          '• White Sneakers\n'
          '• Blue Jeans\n\n'
          'Here are matching products from StyleKart:';
    }

    if (text.contains('white shirt')) {
      return '🤍 WHITE SHIRT OUTFIT\n\n'
          'Try these combinations:\n'
          '• Blue Jeans\n'
          '• Brown Belt\n'
          '• Silver Watch\n'
          '• White Sneakers\n\n'
          'Here are matching StyleKart products:';
    }

    if (text.contains('accessor')) {
      return '👜 ACCESSORY SUGGESTIONS\n\n'
          'Explore watches, sunglasses, chains, bracelets, bags and belts.\n\n'
          'Here are available StyleKart products:';
    }

    if (text.contains('t-shirt') ||
        text.contains('tshirt')) {
      return '👕 T-SHIRT STYLING\n\n'
          'Try casual jeans, sneakers and simple accessories.\n\n'
          'Here are matching StyleKart products:';
    }

    if (text.contains('jeans')) {
      return '👖 JEANS OUTFIT IDEAS\n\n'
          'Pair jeans with casual shirts, T-shirts and sneakers.\n\n'
          'Here are matching StyleKart products:';
    }

    if (text.contains('shoe')) {
      return '👟 FOOTWEAR SUGGESTIONS\n\n'
          'Explore sneakers, casual shoes and sports shoes.\n\n'
          'Here are StyleKart footwear products:';
    }

    if (text.contains('women')) {
      return '👗 WOMEN FASHION\n\n'
          'Explore tops, dresses, kurtis, jeans and handbags.\n\n'
          'Here are available StyleKart products:';
    }

    if (text.contains('men')) {
      return '👔 MEN FASHION\n\n'
          'Explore casual shirts, T-shirts, jeans, sneakers and watches.\n\n'
          'Here are available StyleKart products:';
    }

    if (text.contains('gift')) {
      return '🎁 GIFT IDEAS\n\n'
          'Explore watches, bags and fashion accessories.\n\n'
          'Here are some StyleKart suggestions:';
    }

    if (text.contains('cart')) {
      return '🛒 You can open your StyleKart Cart and review your selected products.';
    }

    if (text.contains('wishlist')) {
      return '❤️ Tap the heart icon on a product to save it to your Wishlist.';
    }

    if (text.contains('discount') ||
        text.contains('offer') ||
        text.contains('sale')) {
      return '🏷️ Explore the StyleKart Home page for available products and offers.';
    }

    if (text == 'hi' ||
        text == 'hello' ||
        text == 'hey' ||
        text == 'hai') {
      return 'Hello! 👋 Welcome to StyleKart!\n\n'
          'What fashion products are you looking for today?';
    }

    if (text.contains('thank')) {
      return 'You are welcome! 😊 Happy shopping with StyleKart!';
    }

    if (productCount > 0) {
      return '✨ Here are some products matching your request from StyleKart:';
    }

    return '😊 I can help you find StyleKart products!\n\n'
        'Try asking:\n'
        '• Suggest accessories for a black shirt\n'
        '• Show me jeans\n'
        '• Suggest shoes\n'
        '• Show women fashion\n'
        '• Show men fashion';
  }

  Future<void> sendMessage() async {
    final message = messageController.text.trim();

    if (message.isEmpty || isTyping) return;

    setState(() {
      messages.add({
        'type': 'user',
        'text': message,
        'products': <Map<String, dynamic>>[],
      });

      messageController.clear();
      isTyping = true;
    });

    scrollToBottom();

    final products = await searchProducts(message);

    if (!mounted) return;

    setState(() {
      messages.add({
        'type': 'bot',
        'text': getBotResponse(message, products.length),
        'products': products,
      });

      isTyping = false;
    });

    scrollToBottom();
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Open product inside StyleKart
  void openProduct(Map<String, dynamic> product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProductDetailsScreen(
          product: product,
        ),
      ),
    );
  }

  Widget productImage(String image) {
    if (image.isEmpty) {
      return Container(
        color: Colors.grey.shade200,
        child: const Icon(
          Icons.shopping_bag_outlined,
          size: 40,
          color: Colors.grey,
        ),
      );
    }

    if (image.startsWith('data:image')) {
      try {
        final base64String = image.split(',').last;

        return Image.memory(
          base64Decode(base64String),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.image_not_supported,
          ),
        );
      } catch (e) {
        return const Icon(Icons.image_not_supported);
      }
    }

    return Image.network(
      image,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: Colors.grey.shade200,
        child: const Icon(
          Icons.image_not_supported,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget buildProductCard(Map<String, dynamic> product) {
    final name = product['name']?.toString() ?? 'Product';

    final price = product['price'] is num
        ? (product['price'] as num).toDouble()
        : double.tryParse(
              product['price']?.toString() ?? '',
            ) ??
            0.0;

    final image = product['image']?.toString() ?? '';

    return Container(
      width: 165,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(12),
            ),
            child: SizedBox(
              height: 125,
              width: double.infinity,
              child: productImage(image),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '₹${price.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.pink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 7),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => openProduct(product),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.pink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'View Product',
                      style: TextStyle(fontSize: 11),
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

  Widget buildMessage(Map<String, dynamic> message) {
    final isUser = message['type'] == 'user';

    final products =
        List<Map<String, dynamic>>.from(
      message['products'] ?? [],
    );

    return Align(
      alignment: isUser
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 350),
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser
              ? Colors.pink
              : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message['text'] ?? '',
              style: TextStyle(
                color: isUser ? Colors.white : Colors.black87,
                fontSize: 14,
                height: 1.5,
              ),
            ),

            if (!isUser && products.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(),
              const Text(
                '🛍️ StyleKart Products',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 10),

              SizedBox(
                height: 245,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    return buildProductCard(products[index]);
                  },
                ),
              ),
            ],

            if (!isUser && products.isEmpty)
              const SizedBox(height: 0),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      appBar: AppBar(
        title: const Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(
                Icons.smart_toy,
                color: Colors.pink,
              ),
            ),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'StyleKart Assistant',
                  style: TextStyle(fontSize: 17),
                ),
                Text(
                  'Fashion Shopping Assistant',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ],
        ),
        backgroundColor: Colors.pink,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                return buildMessage(messages[index]);
              },
            ),
          ),

          if (isTyping)
            const Padding(
              padding: EdgeInsets.all(10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'StyleKart Assistant is finding products...',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 5,
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageController,
                    onSubmitted: (_) => sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Ask about fashion...',
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: Colors.pink,
                  child: IconButton(
                    onPressed: isTyping ? null : sendMessage,
                    icon: const Icon(
                      Icons.send,
                      color: Colors.white,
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
}
