
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

const int maxCompressedImageBytes = 120 * 1024;
const int maxImageDimension = 1400;

// AUTOMATIC IMAGE COMPRESSION
Uint8List compressProductImage(Uint8List originalBytes) {
  final decoded = img.decodeImage(originalBytes, frame: 0);

  if (decoded == null) {
    throw const FormatException(
      'Unsupported image. Choose JPG, PNG or WebP.',
    );
  }

  var workingImage = img.bakeOrientation(decoded);

  final longestSide = math.max(
    workingImage.width,
    workingImage.height,
  );

  if (longestSide > maxImageDimension) {
    final scale = maxImageDimension / longestSide;

    workingImage = img.copyResize(
      workingImage,
      width: (workingImage.width * scale).round(),
      height: (workingImage.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }

  const qualities = [85, 75, 65, 55, 45, 35];

  while (true) {
    // White background for transparent images.
    final jpegImage = img.Image(
      width: workingImage.width,
      height: workingImage.height,
      numChannels: 3,
      backgroundColor: img.ColorRgb8(255, 255, 255),
    );

    img.compositeImage(jpegImage, workingImage);

    for (final quality in qualities) {
      final compressed = img.encodeJpg(
        jpegImage,
        quality: quality,
        chroma: img.JpegChroma.yuv420,
      );

      if (compressed.length <= maxCompressedImageBytes) {
        return compressed;
      }
    }

    final currentLongestSide = math.max(
      workingImage.width,
      workingImage.height,
    );

    if (currentLongestSide <= 320) {
      break;
    }

    workingImage = img.copyResize(
      workingImage,
      width: math.max(
        1,
        (workingImage.width * 0.75).round(),
      ).toInt(),
      height: math.max(
        1,
        (workingImage.height * 0.75).round(),
      ).toInt(),
      interpolation: img.Interpolation.average,
    );
  }

  throw Exception(
    'Could not compress this image enough. Choose another image.',
  );
}

class ProductManagementScreen extends StatefulWidget {
  const ProductManagementScreen({super.key});

  @override
  State<ProductManagementScreen> createState() =>
      _ProductManagementScreenState();
}

class _ProductManagementScreenState
    extends State<ProductManagementScreen> {
  final CollectionReference products =
      FirebaseFirestore.instance.collection('store_products');

  final ImagePicker picker = ImagePicker();

  final List<String> categories = [
    'Men',
    'Women',
    'Shoes',
    'Accessories',
  ];

  String formatSize(int bytes) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  // DISPLAY PRODUCT IMAGE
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

    if (image.startsWith('http://') ||
        image.startsWith('https://')) {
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

  // ADD / EDIT PRODUCT
  Future<void> showProductDialog({
    String? id,
    Map<String, dynamic>? data,
  }) async {
    final nameController = TextEditingController(
      text: data?['name']?.toString() ?? '',
    );

    final priceController = TextEditingController(
      text: data?['price']?.toString() ?? '',
    );

    final existingImage =
        data?['image']?.toString() ?? '';

    final imageController = TextEditingController(
      text: existingImage.startsWith('data:image')
          ? ''
          : existingImage,
    );

    final descriptionController = TextEditingController(
      text: data?['description']?.toString() ?? '',
    );

    String selectedCategory =
        data?['category']?.toString() ?? categories.first;

    Uint8List? selectedImageBytes;

    bool uploading = false;
    bool processingImage = false;
    bool removeExistingImage = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // SELECT AND COMPRESS IMAGE
            Future<void> chooseImage() async {
              if (uploading || processingImage) return;

              setDialogState(() {
                processingImage = true;
              });

              try {
                final XFile? pickedFile =
                    await picker.pickImage(
                  source: ImageSource.gallery,
                );

                if (!dialogContext.mounted) return;

                if (pickedFile == null) {
                  setDialogState(() {
                    processingImage = false;
                  });
                  return;
                }

                final originalBytes =
                    await pickedFile.readAsBytes();

                final compressedBytes =
                    await compute<Uint8List, Uint8List>(
                  compressProductImage,
                  originalBytes,
                );

                if (!dialogContext.mounted) return;

                setDialogState(() {
                  selectedImageBytes = compressedBytes;
                  imageController.clear();
                  removeExistingImage = false;
                  processingImage = false;
                });

                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(
                  SnackBar(
                    content: Text(
                      'Image compressed: '
                      '${formatSize(originalBytes.length)} → '
                      '${formatSize(compressedBytes.length)}',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                if (!dialogContext.mounted) return;

                setDialogState(() {
                  processingImage = false;
                });

                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(
                  SnackBar(
                    content: Text('Image processing failed: $e'),
                  ),
                );
              }
            }

            // IMAGE PREVIEW
            Widget preview;

            if (selectedImageBytes != null) {
              preview = Image.memory(
                selectedImageBytes!,
                width: 120,
                height: 120,
                fit: BoxFit.cover,
              );
            } else {
              final previewValue =
                  imageController.text.trim().isNotEmpty
                      ? imageController.text.trim()
                      : (removeExistingImage ? '' : existingImage);

              preview = productImage(
                previewValue,
                size: 120,
              );
            }

            return AlertDialog(
              title: Text(
                id == null ? 'Add Product' : 'Edit Product',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 130,
                      height: 130,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: preview,
                      ),
                    ),

                    const SizedBox(height: 10),

                    OutlinedButton.icon(
                      onPressed: uploading || processingImage
                          ? null
                          : chooseImage,
                      icon: processingImage
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.photo_library),
                      label: Text(
                        processingImage
                            ? 'Compressing image...'
                            : 'Choose from Gallery',
                      ),
                    ),

                    const SizedBox(height: 5),

                    const Text(
                      'Photo will be automatically resized and compressed.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 11,
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Product Name',
                      ),
                    ),

                    TextField(
                      controller: priceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price',
                      ),
                    ),

                    TextField(
                      controller: imageController,
                      onChanged: (_) {
                        setDialogState(() {
                          selectedImageBytes = null;
                          removeExistingImage = false;
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: 'Image URL (optional)',
                      ),
                    ),

                    if (existingImage.isNotEmpty)
                      TextButton.icon(
                        onPressed: uploading || processingImage
                            ? null
                            : () {
                                setDialogState(() {
                                  selectedImageBytes = null;
                                  removeExistingImage = true;
                                  imageController.clear();
                                });
                              },
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Remove current image',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),

                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue:
                          categories.contains(selectedCategory)
                              ? selectedCategory
                              : categories.first,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                      ),
                      items: categories.map((category) {
                        return DropdownMenuItem<String>(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: uploading || processingImage
                          ? null
                          : (value) {
                              if (value != null) {
                                setDialogState(() {
                                  selectedCategory = value;
                                });
                              }
                            },
                    ),
                  ],
                ),
              ),

              actions: [
                TextButton(
                  onPressed: uploading || processingImage
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),

                ElevatedButton(
                  onPressed: uploading || processingImage
                      ? null
                      : () async {
                          final name =
                              nameController.text.trim();

                          final price = double.tryParse(
                            priceController.text.trim(),
                          );

                          if (name.isEmpty ||
                              price == null ||
                              !price.isFinite ||
                              price <= 0) {
                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter valid product name and price',
                                ),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            uploading = true;
                          });

                          String imageValue;

                          if (selectedImageBytes != null) {
                            imageValue =
                                'data:image/jpeg;base64,'
                                '${base64Encode(selectedImageBytes!)}';
                          } else if (
                              imageController.text.trim().isNotEmpty) {
                            imageValue =
                                imageController.text.trim();
                          } else if (removeExistingImage) {
                            imageValue = '';
                          } else {
                            imageValue = existingImage;
                          }

                          final productData = {
                            'name': name,
                            'price': price,
                            'image': imageValue,
                            'description':
                                descriptionController.text.trim(),
                            'category': selectedCategory,
                          };

                          try {
                            if (id == null) {
                              await products.add({
                                ...productData,
                                'createdAt':
                                    FieldValue.serverTimestamp(),
                              });
                            } else {
                              await products.doc(id).update(
                                productData,
                              );
                            }

                            if (!dialogContext.mounted) return;

                            Navigator.pop(dialogContext);

                            if (mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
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
                            if (!dialogContext.mounted) return;

                            setDialogState(() {
                              uploading = false;
                            });

                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(
                              SnackBar(
                                content: Text('Save failed: $e'),
                              ),
                            );
                          }
                        },
                  child: uploading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Text(id == null ? 'Add' : 'Update'),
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
  }

  // DELETE PRODUCT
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
          const SnackBar(
            content: Text('Product deleted'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  // MAIN SCREEN
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Management'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showProductDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),

      body: StreamBuilder<QuerySnapshot>(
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
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];

              final data =
                  doc.data() as Map<String, dynamic>;

              final name =
                  data['name']?.toString() ?? 'No name';

              final price =
                  data['price']?.toString() ?? '0';

              final image =
                  data['image']?.toString() ?? '';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: productImage(image),

                  title: Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  subtitle: Text(
                    '₹$price\n${data['category'] ?? ''}',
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
    );
  }
}
