
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../loginScreen.dart';
import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String deleteClientAccountUrl =
    'https://hirabe.com/fundylist/deleteClientAccount.php';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key, required String userId});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final TextEditingController passwordController =
  TextEditingController();

  final TextEditingController confirmationController =
  TextEditingController();

  bool isDeleting = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    passwordController.dispose();
    confirmationController.dispose();
    super.dispose();
  }

  Future<void> deleteAccount() async {
    final password = passwordController.text.trim();
    final confirmation =
    confirmationController.text.trim().toUpperCase();

    if (password.isEmpty) {
      _showMessage('Please enter your account password.');
      return;
    }

    if (confirmation != 'DELETE') {
      _showMessage('Please type DELETE to confirm.');
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_rounded, color: fundyRed),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Final Confirmation',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Are you absolutely sure you want to permanently delete '
                'your FundyList account? This action cannot be undone.',
            style: TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text(
                'CANCEL',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('DELETE ACCOUNT'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) return;

    await _performDeletion(password);
  }

  Future<void> _performDeletion(String password) async {
    if (isDeleting) return;

    setState(() => isDeleting = true);

    try {
      final rawId = await SessionManager.getUserId();
      final clientId = int.tryParse(rawId.toString());

      if (clientId == null || clientId <= 0) {
        throw Exception('Unable to identify your account. Please log in again.');
      }

      final response = await http
          .post(
        Uri.parse(deleteClientAccountUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'client_id': clientId,
          'password': password,
          'confirmation': 'DELETE',
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server error (${response.statusCode}). Please try again.',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid response from the server.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to delete your account.',
        );
      }

      if (!mounted) return;

      await SessionManager.logout();

      if (!mounted) return;

      passwordController.clear();
      confirmationController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account has been deleted successfully.'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
            (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => isDeleting = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: fundyBlack,
      ),
    );
  }

  Widget _buildWarningItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.09),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 21,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: fundyBlack,
        title: const Text(
          'Delete Account',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: fundyBlack,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(23),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [fundyRed, fundyDarkRed],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.white,
                    size: 57,
                  ),
                  SizedBox(height: 13),
                  Text(
                    'Delete Your Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'We are sorry to see you go. Please review '
                        'the information below before continuing.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 23),
            const Text(
              'Before you delete your account',
              style: TextStyle(
                color: fundyBlack,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 17),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade100),
              ),
              child: Column(
                children: [
                  _buildWarningItem(
                    icon: Icons.person_off_rounded,
                    title: 'Account access',
                    description:
                    'You will no longer be able to access this account.',
                  ),
                  _buildWarningItem(
                    icon: Icons.calendar_month_rounded,
                    title: 'Bookings and projects',
                    description:
                    'Your client account and associated booking records '
                        'may be removed according to the server deletion policy.',
                  ),
                  _buildWarningItem(
                    icon: Icons.lock_reset_rounded,
                    title: 'Permanent action',
                    description:
                    'Once deleted, your account cannot be restored.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              'Confirm your identity',
              style: TextStyle(
                color: fundyBlack,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Enter your current password and type DELETE below.',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: obscurePassword,
              enabled: !isDeleting,
              decoration: InputDecoration(
                labelText: 'Account password',
                prefixIcon: const Icon(
                  Icons.lock_outline_rounded,
                  color: fundyRed,
                ),
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() {
                      obscurePassword = !obscurePassword;
                    });
                  },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: Colors.grey,
                  ),
                ),
                filled: true,
                fillColor: Colors.white,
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
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: confirmationController,
              enabled: !isDeleting,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Type DELETE to confirm',
                prefixIcon: const Icon(
                  Icons.edit_note_rounded,
                  color: fundyRed,
                ),
                filled: true,
                fillColor: Colors.white,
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
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 23),
            SizedBox(
              height: 53,
              child: ElevatedButton.icon(
                onPressed: isDeleting ? null : deleteAccount,
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  disabledBackgroundColor: Colors.grey,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: isDeleting
                    ? const SizedBox(
                  height: 19,
                  width: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.delete_forever_rounded),
                label: Text(
                  isDeleting
                      ? 'DELETING ACCOUNT...'
                      : 'PERMANENTLY DELETE ACCOUNT',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: isDeleting
                    ? null
                    : () => Navigator.pop(context),
                child: const Text(
                  'CANCEL AND GO BACK',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 15),
          ],
        ),
      ),
    );
  }
}
