
import 'package:flutter/material.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController messageController =
      TextEditingController();

  final List<Map<String, String>> messages = [
    {
      'type': 'bot',
      'text':
          'Hi! Welcome to StyleKart Fashion Assistant! 👋\n\nAsk me about fashion, outfits, categories or shopping tips.'
    },
  ];

  bool isTyping = false;

  String getBotResponse(String message) {
    final text = message.toLowerCase();

    if (text.contains('hello') ||
        text.contains('hi') ||
        text.contains('hey')) {
      return 'Hello! 👋 Welcome to StyleKart. How can I help you today?';
    }

    if (text.contains('men')) {
      return '👔 Men\'s Fashion Suggestions:\n\n• Casual T-Shirts\n• Shirts\n• Jeans\n• Sneakers\n\nExplore the Men category in StyleKart!';
    }

    if (text.contains('women')) {
      return '👗 Women\'s Fashion Suggestions:\n\n• Dresses\n• Tops\n• Kurtis\n• Jeans\n• Fashion Accessories\n\nExplore the Women category!';
    }

    if (text.contains('shoe')) {
      return '👟 Shoe Suggestions:\n\n• Casual Sneakers\n• Sports Shoes\n• Formal Shoes\n• Sandals\n\nChoose according to your activity and comfort.';
    }

    if (text.contains('accessor')) {
      return '👜 Accessories Suggestions:\n\n• Watches\n• Bags\n• Sunglasses\n• Belts\n• Fashion Jewellery';
    }

    if (text.contains('gift')) {
      return '🎁 Gift Ideas:\n\n• Fashion Accessories\n• Casual T-Shirts\n• Bags\n• Watches\n\nChoose something based on the recipient\'s interests!';
    }

    if (text.contains('discount') ||
        text.contains('offer') ||
        text.contains('sale')) {
      return '🏷️ Check the StyleKart home page and product listings for available offers and prices.';
    }

    if (text.contains('cart')) {
      return '🛒 You can add products to your cart using the Add to Cart button. Open Cart to review your selections.';
    }

    if (text.contains('wishlist')) {
      return '❤️ Tap the heart icon on a product to add it to your Wishlist. You can view saved products from the Wishlist tab.';
    }

    if (text.contains('fashion') ||
        text.contains('style') ||
        text.contains('outfit')) {
      return '✨ Fashion Tips:\n\n• Choose comfortable outfits.\n• Try colours that you enjoy.\n• Match accessories with your outfit.\n• Choose suitable footwear.\n\nWhat category are you interested in?';
    }

    if (text.contains('thank')) {
      return 'You are welcome! 😊 Happy shopping with StyleKart!';
    }

    if (text.contains('help')) {
      return 'I can help you with:\n\n👔 Men\'s Fashion\n👗 Women\'s Fashion\n👟 Shoes\n👜 Accessories\n🎁 Gift Ideas\n🛒 Shopping Tips\n\nType your question!';
    }

    return 'Thanks for your question! 😊\n\nI can currently help with fashion suggestions, product categories, shoes, accessories, wishlist and cart.\n\nTry asking: "Suggest men\'s fashion" or "Give me outfit ideas".';
  }

  void sendMessage() {
    final message = messageController.text.trim();

    if (message.isEmpty) return;

    setState(() {
      messages.add({
        'type': 'user',
        'text': message,
      });

      messageController.clear();
      isTyping = true;
    });

    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;

      setState(() {
        messages.add({
          'type': 'bot',
          'text': getBotResponse(message),
        });

        isTyping = false;
      });
    });
  }

  Widget buildMessage(Map<String, String> message) {
    final isUser = message['type'] == 'user';

    return Align(
      alignment:
          isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 290),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isUser ? Colors.pink : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          message['text'] ?? '',
          style: TextStyle(
            color: isUser ? Colors.white : Colors.black87,
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                  'Fashion Help',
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
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                return buildMessage(messages[index]);
              },
            ),
          ),

          if (isTyping)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Assistant is typing...',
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
                      contentPadding: const EdgeInsets.symmetric(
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
