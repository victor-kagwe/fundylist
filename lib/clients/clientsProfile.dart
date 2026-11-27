import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class ClientsProfile extends StatefulWidget {
  const ClientsProfile({super.key});

  @override
  State<ClientsProfile> createState() => _ClientsProfileState();
}

class _ClientsProfileState extends State<ClientsProfile> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/clientProfile.php';

  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();

  int? userId;

  bool isLoading = true;
  bool isSaving = false;
  bool isEditing = false;

  String createdAt = '';

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<void> showPopup({
    required bool success,
    required String title,
    required String message,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 25, 24, 12),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 75,
                width: 75,
                decoration: BoxDecoration(
                  color: success
                      ? Colors.green.withValues(alpha: 0.10)
                      : fundyRed.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  success
                      ? Icons.check_circle_rounded
                      : Icons.error_rounded,
                  size: 52,
                  color: success ? Colors.green : fundyRed,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: fundyBlack,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  height: 1.5,
                ),
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<Map<String, dynamic>> sendRequest(
      Map<String, dynamic> body,
      ) async {
    final response = await http
        .post(
      Uri.parse(apiUrl),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    )
        .timeout(const Duration(seconds: 30));

    final dynamic decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid server response.');
    }

    return decoded;
  }

  Future<void> loadProfile() async {
    setState(() {
      isLoading = true;
    });

    try {
      userId = await SessionManager.getUserId();

      if (userId == null || userId! <= 0) {
        throw Exception('Your login session has expired. Please log in again.');
      }

      final data = await sendRequest({
        'action': 'fetch',
        'user_id': userId,
      });

      if (data['success'] != true) {
        throw Exception(
          data['message'] ?? 'Unable to load your profile.',
        );
      }

      final client = data['client'];

      if (client is! Map) {
        throw const FormatException('Invalid profile information.');
      }

      if (!mounted) return;

      setState(() {
        nameController.text = (client['fullName'] ?? '').toString();
        emailController.text = (client['email'] ?? '').toString();
        phoneController.text = (client['phoneNumber'] ?? '').toString();
        createdAt = (client['created_at'] ?? '').toString();
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      await showPopup(
        success: false,
        title: 'Profile Loading Failed',
        message: _errorMessage(e),
      );
    }
  }

  Future<void> updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (userId == null) {
      await showPopup(
        success: false,
        title: 'Update Failed',
        message: 'Your account session could not be verified.',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      isSaving = true;
    });

    try {
      final data = await sendRequest({
        'action': 'update',
        'user_id': userId,
        'fullName': nameController.text.trim(),
        'email': emailController.text.trim(),
        'phoneNumber': phoneController.text.trim(),
      });

      if (data['success'] != true) {
        throw Exception(
          data['message'] ?? 'Unable to update your profile.',
        );
      }

      final client = data['client'];

      if (client is! Map) {
        throw const FormatException('Invalid updated profile response.');
      }

      final updatedName = (client['fullName'] ?? '').toString();
      final updatedEmail = (client['email'] ?? '').toString();
      final updatedPhone = (client['phoneNumber'] ?? '').toString();

      // Update the locally stored session details.
      await SessionManager.updateSession(
        fullName: updatedName,
        email: updatedEmail,
        phoneNumber: updatedPhone,
      );

      if (!mounted) return;

      setState(() {
        nameController.text = updatedName;
        emailController.text = updatedEmail;
        phoneController.text = updatedPhone;
        isEditing = false;
        isSaving = false;
        createdAt = (client['created_at'] ?? createdAt).toString();
      });

      await showPopup(
        success: true,
        title: 'Profile Updated!',
        message: data['message'] ??
            'Your account details have been updated successfully.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      await showPopup(
        success: false,
        title: 'Update Failed',
        message: _errorMessage(e),
      );
    }
  }

  String _errorMessage(Object error) {
    if (error is FormatException) {
      return 'The server returned an invalid response. Please try again.';
    }

    if (error is http.ClientException) {
      return 'Unable to communicate with the server.';
    }

    final message = error.toString().replaceFirst('Exception: ', '');

    if (message.contains('TimeoutException')) {
      return 'The request timed out. Please check your connection.';
    }

    return message;
  }

  void cancelEditing() {
    setState(() {
      isEditing = false;
    });

    loadProfile();
  }

  Widget buildField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    required TextInputType keyboardType,
    required String? Function(String?) validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: fundyBlack,
          ),
        ),
        const SizedBox(height: 9),
        TextFormField(
          controller: controller,
          readOnly: !isEditing,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: fundyRed),
            filled: true,
            fillColor: isEditing ? Colors.white : fundyGrey,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: fundyRed,
                width: 1.5,
              ),
            ),
            suffixIcon: !isEditing
                ? const Icon(Icons.lock_outline, color: Colors.grey)
                : null,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: isLoading || isSaving ? null : loadProfile,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh profile',
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: fundyRed),
      )
          : RefreshIndicator(
        color: fundyRed,
        onRefresh: loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 550),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),

                    Center(
                      child: Container(
                        height: 105,
                        width: 105,
                        decoration: BoxDecoration(
                          color: fundyRed.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          size: 65,
                          color: fundyRed,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      nameController.text.isEmpty
                          ? 'Your Profile'
                          : nameController.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        color: fundyBlack,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Manage your FundyList account details',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey,
                      ),
                    ),

                    const SizedBox(height: 30),

                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Personal Information',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: fundyBlack,
                                  ),
                                ),
                              ),
                              if (!isEditing)
                                TextButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      isEditing = true;
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.edit_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Edit'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: fundyRed,
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 23),

                          buildField(
                            label: 'Full Name',
                            hint: 'Enter your full name',
                            controller: nameController,
                            icon: Icons.person_outline,
                            keyboardType: TextInputType.name,
                            validator: (value) {
                              if (value == null ||
                                  value.trim().length < 3) {
                                return 'Please enter your full name';
                              }
                              if (value.trim().length > 150) {
                                return 'Name is too long';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 20),

                          buildField(
                            label: 'Email Address',
                            hint: 'Enter your email address',
                            controller: emailController,
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(value.trim())) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 20),

                          buildField(
                            label: 'Phone Number',
                            hint: 'e.g. +254712345678',
                            controller: phoneController,
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(
                                    r'^\+?[0-9]{7,19}$',
                                  ).hasMatch(value.trim())) {
                                return 'Enter a valid phone number';
                              }
                              return null;
                            },
                          ),

                          if (createdAt.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            const Divider(),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 17,
                                  color: Colors.grey,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    'Member since: ${createdAt.split(' ').first}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],

                          if (isEditing) ...[
                            const SizedBox(height: 27),
                            SizedBox(
                              height: 54,
                              child: ElevatedButton(
                                onPressed:
                                isSaving ? null : updateProfile,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: fundyRed,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(14),
                                  ),
                                ),
                                child: isSaving
                                    ? const SizedBox(
                                  height: 23,
                                  width: 23,
                                  child:
                                  CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                                    : const Text(
                                  'SAVE CHANGES',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            SizedBox(
                              height: 50,
                              child: OutlinedButton(
                                onPressed:
                                isSaving ? null : cancelEditing,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: fundyBlack,
                                  side: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'CANCEL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: fundyRed.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: fundyRed,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Your account information is kept private. '
                                  'Your password is not displayed or changed '
                                  'from this profile page.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: fundyBlack,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
