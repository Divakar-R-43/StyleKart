
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController nameController =
      TextEditingController();

  Uint8List? profileImageBytes;
  bool isSaving = false;

  User? get currentUser => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();

    final user = currentUser;

    debugPrint('CURRENT FIREBASE USER: $user');
    debugPrint('CURRENT FIREBASE EMAIL: ${user?.email}');

    nameController.text = user?.displayName ?? '';
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    try {
      final picker = ImagePicker();

      final image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        profileImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Image error: $e')),
      );
    }
  }

  Future<void> updateProfile() async {
    final user = currentUser;
    final name = nameController.text.trim();

    if (user == null) {
      showMessage('Please login again.');
      return;
    }

    if (name.isEmpty) {
      showMessage('Please enter your name.');
      return;
    }

    setState(() => isSaving = true);

    try {
      await user.updateDisplayName(name);
      await user.reload();

      if (!mounted) return;

      setState(() {});
      showMessage('Profile updated successfully!');
    } catch (e) {
      if (!mounted) return;
      showMessage('Update failed: $e');
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> changePassword() async {
    final user = currentUser;

    if (user == null) {
      showMessage('Please login again.');
      return;
    }

    final controller = TextEditingController();

    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Change Password'),
          content: TextField(
            controller: controller,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'New Password',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, controller.text);
              },
              child: const Text('Update'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (password == null || password.isEmpty) return;

    if (password.length < 6) {
      showMessage('Password must be at least 6 characters.');
      return;
    }

    try {
      await user.updatePassword(password);

      if (!mounted) return;
      showMessage('Password changed successfully!');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      showMessage(e.message ?? 'Password update failed.');
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.pink,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            GestureDetector(
              onTap: pickImage,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.pink,
                    child: ClipOval(
                      child: profileImageBytes != null
                          ? Image.memory(
                              profileImageBytes!,
                              width: 120,
                              height: 120,
                              fit: BoxFit.cover,
                            )
                          : const Icon(
                              Icons.person,
                              size: 65,
                              color: Colors.white,
                            ),
                    ),
                  ),
                  const Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 19,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.camera_alt,
                        color: Colors.pink,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Tap photo to change profile picture',
              style: TextStyle(color: Colors.grey),
            ),

            const SizedBox(height: 20),

            const Text(
              'Welcome to StyleKart!',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 25),

            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Your Name',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSaving ? null : updateProfile,
                icon: const Icon(Icons.save),
                label: Text(
                  isSaving ? 'Saving...' : 'Update Profile',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.pink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(15),
                ),
              ),
            ),

            const SizedBox(height: 20),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.email,
                  color: Colors.pink,
                ),
                title: const Text('Email Address'),
                subtitle: Text(
                  user?.email ?? 'No active Firebase user',
                ),
              ),
            ),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.verified_user,
                  color: Colors.pink,
                ),
                title: const Text('Account Status'),
                subtitle: Text(
                  user == null
                      ? 'Not logged in'
                      : user.emailVerified
                          ? 'Verified'
                          : 'Email account not verified',
                ),
              ),
            ),

            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: changePassword,
                icon: const Icon(Icons.lock),
                label: const Text('Change Password'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.pink,
                  padding: const EdgeInsets.all(15),
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Thank you for shopping with StyleKart!',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
