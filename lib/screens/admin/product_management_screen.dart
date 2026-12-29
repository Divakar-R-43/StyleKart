import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';

const int maxCompressedImageBytes = 120 * 1024;
const int maxImageDimension = 1400;

Uint8List compressProductImage(Uint8List originalBytes) {
  final decoded = img.decodeImage(originalBytes);

  if (decoded == null) {
    throw const FormatException('Unsupported image format.');
  }

  var working = img.bakeOrientation(decoded);
  final longest = math.max(working.width, working.height);

  if (longest > maxImageDimension) {
    final scale = maxImageDimension / longest;
    working = img.copyResize(
      working,
      width: (working.width * scale).round(),
      height: (working.height * scale).round(),
    );
  }

  while (true) {
    final jpg = img.Image(
      width: working.width,
      height: working.height,
      numChannels: 3,
      backgroundColor: img.ColorRgb8(255, 255, 255),
    );

    img.compositeImage(jpg, working);

    for (final quality in [85, 75, 65, 55, 45, 35]) {
      final bytes = img.encodeJpg(jpg, quality: quality);
      if (bytes.length <= maxCompressedImageBytes) {
        return Uint8List.fromList(bytes);
      }
    }

    if (math.max(working.width, working.height) <= 320) {
      break;
    }

    working = img.copyResize(
      working,
      width: math.max(1, (working.width * 0.75).round()),
      height: math.max(1, (working.height * 0.75).round()),
    );
  }

  throw Exception('Image could not be compressed enough.');
}

// CSV parser supporting quoted commas and escaped quotes.
List<List<String>> parseCsv(String input) {
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;

  for (var i = 0; i < input.length; i++) {
    final char = input[i];

    if (char == '"') {
      if (quoted && i + 1 < input.length && input[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (char == ',' && !quoted) {
      row.add(field.toString().trim());
      field = StringBuffer();
    } else if ((char == '\n' || char == '\r') && !quoted) {
      if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
        i++;
      }

      row.add(field.toString().trim());

      if (row.any((value) => value.isNotEmpty)) {
        rows.add(row);
      }

      row = [];
      field = StringBuffer();
    } else {
      field.write(char);
    }
  }

  row.add(field.toString().trim());

  if (row.any((value) => value.isNotEmpty)) {
    rows.add(row);
  }

  return rows;
}

class ProductManagementScreen extends StatefulWidget {
  const ProductManagementScreen({super.key});

  @override
  State<ProductManagementScreen> createState() =>
      _ProductManagementScreenState();
}

class _ProductManagementScreenState
    extends State<ProductManagementScreen> {
  final CollectionReference<Map<String, dynamic>> products =
      FirebaseFirestore.instance.collection('store_products');

  final ImagePicker picker = ImagePicker();

  final List<String> categories = [
    'Men',
    'Women',
    'Shoes',
    'Accessories',
  ];

  bool bulkUploading = false;
  int uploadProgress = 0;
  int uploadTotal = 0;

  String formatSize(int bytes) =>
      '${(bytes / 1024).toStringAsFixed(1)} KB';

  Widget productImage(String image, {double size = 55}) {
    if (image.startsWith('data:image')) {
      try {
        return Image.memory(
          base64Decode(image.split(',').last),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              Icon(Icons.shopping_bag, size: size * 0.7),
        );
      } catch (_) {
        return Icon(Icons.shopping_bag, size: size * 0.7);
      }
    }

    if (image.startsWith('http://') || image.startsWith('https://')) {
      return Image.network(
        image,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            Icon(Icons.shopping_bag, size: size * 0.7),
      );
    }

    return Icon(Icons.shopping_bag, size: size * 0.7);
  }

  Future<void> showProductDialog({
    String? id,
    Map<String, dynamic>? data,
  }) async {
    final nameController =
        TextEditingController(text: data?['name']?.toString() ?? '');

    final priceController =
        TextEditingController(text: data?['price']?.toString() ?? '');

    final imageController =
        TextEditingController(text: data?['image']?.toString() ?? '');

    final descriptionController =
        TextEditingController(text: data?['description']?.toString() ?? '');

    final stockController =
        TextEditingController(text: data?['stock']?.toString() ?? '10');

    String category = data?['category']?.toString() ?? categories.first;

    Uint8List? selectedBytes;
    bool saving = false;
    bool processing = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> chooseImage() async {
              setDialogState(() => processing = true);

              try {
                final file = await picker.pickImage(
                  source: ImageSource.gallery,
                );

                if (file == null) {
                  setDialogState(() => processing = false);
                  return;
                }

                final original = await file.readAsBytes();

                final compressed = await compute(
                  compressProductImage,
                  original,
                );

                setDialogState(() {
                  selectedBytes = compressed;
                  imageController.clear();
                  processing = false;
                });

                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Image: ${formatSize(original.length)} → '
                        '${formatSize(compressed.length)}',
                      ),
                    ),
                  );
                }
              } catch (e) {
                setDialogState(() => processing = false);

                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('Image error: $e')),
                  );
                }
              }
            }

            Widget preview;

            if (selectedBytes != null) {
              preview = Image.memory(
                selectedBytes!,
                width: 110,
                height: 110,
                fit: BoxFit.cover,
              );
            } else {
              preview = productImage(
                imageController.text.trim(),
                size: 110,
              );
            }

            return AlertDialog(
              title: Text(id == null ? 'Add Product' : 'Edit Product'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: preview,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed:
                            saving || processing ? null : chooseImage,
                        icon: const Icon(Icons.photo_library),
                        label: Text(
                          processing ? 'Processing...' : 'Choose Image',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Product Name *',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: priceController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Selling Price *',
                          prefixText: '₹ ',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: imageController,
                        onChanged: (_) {
                          setDialogState(() => selectedBytes = null);
                        },
                        decoration: const InputDecoration(
                          labelText: 'Image URL (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: categories.contains(category)
                            ? category
                            : categories.first,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                        ),
                        items: categories.map((value) {
                          return DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          );
                        }).toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => category = value);
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: stockController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stock Quantity',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving || processing
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: saving || processing
                      ? null
                      : () async {
                          final name = nameController.text.trim();

                          final price =
                              double.tryParse(priceController.text.trim());

                          final stock =
                              int.tryParse(stockController.text.trim()) ?? 0;

                          if (name.isEmpty ||
                              price == null ||
                              !price.isFinite ||
                              price <= 0 ||
                              stock < 0) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter a valid name, price and stock.',
                                ),
                              ),
                            );
                            return;
                          }

                          setDialogState(() => saving = true);

                          final imageValue = selectedBytes != null
                              ? 'data:image/jpeg;base64,'
                                  '${base64Encode(selectedBytes!)}'
                              : imageController.text.trim();

                          final productData = <String, dynamic>{
                            'name': name,
                            'price': price,
                            'image': imageValue,
                            'description':
                                descriptionController.text.trim(),
                            'category': category,
                            'stock': stock,
                            'updatedAt': FieldValue.serverTimestamp(),
                          };

                          try {
                            if (id == null) {
                              await products.add({
                                ...productData,
                                'createdAt': FieldValue.serverTimestamp(),
                              });
                            } else {
                              await products.doc(id).update(productData);
                            }

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }

                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    id == null
                                        ? 'Product added successfully'
                                        : 'Product updated successfully',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => saving = false);

                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text('Save failed: $e')),
                              );
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(id == null ? 'Add Product' : 'Update Product'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    priceController.dispose();
    imageController.dispose();
    descriptionController.dispose();
    stockController.dispose();
  }

  // CSV columns:
  // name,price,image,description,category,stock
  Future<void> downloadCsvTemplate() async {
    const template =
        'name,price,image,description,category,stock\n'
        'Cotton T Shirt,599,https://example.com/shirt.jpg,'
        'Comfortable cotton shirt,Men,20\n'
        'Women Handbag,999,https://example.com/bag.jpg,'
        'Daily use handbag,Accessories,15\n'
        'Running Shoes,1499,https://example.com/shoes.jpg,'
        'Lightweight running shoes,Shoes,10\n';

    await Clipboard.setData(
      const ClipboardData(text: template),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'CSV template copied. Paste into Excel and save as CSV.',
        ),
      ),
    );
  }

  // Bulk CSV upload
  Future<void> bulkUploadCsv() async {
    if (bulkUploading) return;

    try {
      // FIX 2: Updated FilePicker API.
      final selectedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (selectedFiles.isEmpty) return;

      final bytes = await selectedFiles.first.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception('Could not read CSV file.');
      }

      final content = utf8.decode(bytes, allowMalformed: true);
      final rows = parseCsv(content);

      if (rows.length < 2) {
        throw Exception('CSV has no product rows.');
      }

      final headers = rows.first
          .map((value) => value.trim().toLowerCase())
          .toList();

      final required = [
        'name',
        'price',
        'image',
        'description',
        'category',
      ];

      for (final header in required) {
        if (!headers.contains(header)) {
          throw Exception('CSV is missing column: $header');
        }
      }

      int column(String name) => headers.indexOf(name);

      final existingSnapshot = await products.get();

      final existingNames = existingSnapshot.docs.map((doc) {
        final data = doc.data();

        return '${(data['name'] ?? '').toString().trim().toLowerCase()}|'
            '${(data['category'] ?? '').toString().trim().toLowerCase()}';
      }).toSet();

      final newProducts = <Map<String, dynamic>>[];
      final seen = <String>{};

      int invalid = 0;
      int duplicates = 0;

      for (final row in rows.skip(1)) {
        String value(String key) {
          final index = column(key);

          if (index < 0 || index >= row.length) return '';

          return row[index].trim();
        }

        final name = value('name');
        final price = double.tryParse(value('price'));
        final image = value('image');
        final description = value('description');
        final category = value('category');

        final stockText = value('stock');
        final stock = stockText.isEmpty ? 10 : int.tryParse(stockText);

        if (name.isEmpty ||
            price == null ||
            !price.isFinite ||
            price <= 0 ||
            stock == null ||
            stock < 0) {
          invalid++;
          continue;
        }

        final key = '${name.toLowerCase()}|${category.toLowerCase()}';

        if (existingNames.contains(key) || !seen.add(key)) {
          duplicates++;
          continue;
        }

        newProducts.add({
          'name': name,
          'price': price,
          'image': image,
          'description': description,
          'category':
              categories.contains(category) ? category : 'Accessories',
          'stock': stock,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (newProducts.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'No new products. Invalid: $invalid, '
                'duplicates: $duplicates',
              ),
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      setState(() {
        bulkUploading = true;
        uploadProgress = 0;
        uploadTotal = newProducts.length;
      });

      // Firestore batch supports up to 500 writes.
      // Upload 400 products per batch for safety.
      for (var start = 0; start < newProducts.length; start += 400) {
        final batch = FirebaseFirestore.instance.batch();

        final end = math.min(start + 400, newProducts.length);

        for (var i = start; i < end; i++) {
          final ref = products.doc();
          batch.set(ref, newProducts[i]);
        }

        await batch.commit();

        if (mounted) {
          setState(() => uploadProgress = end);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Uploaded ${newProducts.length} products. '
              'Duplicates: $duplicates, Invalid: $invalid',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bulk upload failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          bulkUploading = false;
          uploadProgress = 0;
          uploadTotal = 0;
        });
      }
    }
  }

  Future<void> deleteProduct(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product?'),
        content: const Text(
          'Are you sure you want to delete this product?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await products.doc(id).delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Management'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'CSV template',
            onPressed: downloadCsvTemplate,
            icon: const Icon(Icons.description_outlined),
          ),
          IconButton(
            tooltip: 'Bulk CSV Upload',
            onPressed: bulkUploading ? null : bulkUploadCsv,
            icon: const Icon(Icons.upload_file),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: bulkUploading ? null : () => showProductDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          if (bulkUploading)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: uploadTotal == 0
                        ? null
                        : uploadProgress / uploadTotal,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Uploading $uploadProgress / $uploadTotal products',
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.upload_file,
                      color: Colors.deepPurple,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Upload 100+ products using a CSV file.',
                      ),
                    ),
                    FilledButton(
                      onPressed: bulkUploading ? null : bulkUploadCsv,
                      child: const Text('Bulk Upload'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: products.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error: ${snapshot.error}'),
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No products available. Add your first product.',
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();

                    final name =
                        data['name']?.toString() ?? 'No name';

                    final price =
                        data['price']?.toString() ?? '0';

                    final category =
                        data['category']?.toString() ?? '';

                    final image =
                        data['image']?.toString() ?? '';

                    final stock =
                        data['stock']?.toString() ?? '10';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(10),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 58,
                            height: 58,
                            color: Colors.grey.shade100,
                            alignment: Alignment.center,
                            child: productImage(image, size: 58),
                          ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '₹$price  •  $category\nStock: $stock',
                        ),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              showProductDialog(
                                id: doc.id,
                                data: data,
                              );
                            } else if (value == 'delete') {
                              deleteProduct(doc.id);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}