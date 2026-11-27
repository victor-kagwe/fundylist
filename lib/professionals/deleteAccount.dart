
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';
import 'package:fundylist/loginScreen.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String deleteProfessionalAccountUrl =
    'https://hirabe.com/fundylist/deleteProfessionalAccount.php';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() =>
      _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  bool isDeleting = false;
  bool confirmationChecked = false;

  // --------------------------------------------------
  // DELETE ACCOUNT
  // --------------------------------------------------

  Future<void> _deleteAccount() async {
    if (isDeleting) return;

    if (!confirmationChecked) {
      _showMessage(
        'Please confirm that you understand the consequences.',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: fundyRed,
                size: 28,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Delete Account?',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: fundyBlack,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Are you absolutely sure you want to delete your '
                'FundyList professional account?\n\n'
                'This action may permanently remove your account '
                'and associated information. You may lose access '
                'to your services, bookings and account history.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Colors.black87,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: fundyBlack,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Delete permanently',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await _performAccountDeletion();
  }

  // --------------------------------------------------
  // API REQUEST
  // --------------------------------------------------

  Future<void> _performAccountDeletion() async {
    setState(() {
      isDeleting = true;
    });

    try {
      final professionalId = await SessionManager.getUserId();

      if (professionalId == null) {
        throw Exception(
          'Unable to identify your account. Please log in again.',
        );
      }

      final response = await http
          .post(
        Uri.parse(deleteProfessionalAccountUrl),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'delete_account',
          'professional_id': professionalId,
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
        throw Exception('Invalid server response.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to delete your account.',
        );
      }

      if (!mounted) return;

      // Account deletion succeeded on the server.
      await SessionManager.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
            (route) => false,
      );
    } on FormatException {
      _showMessage(
        'The server returned an invalid response.',
        isError: true,
      );
    } on http.ClientException catch (e) {
      _showMessage(
        'Network error: ${e.message}',
        isError: true,
      );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isDeleting = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // MESSAGE
  // --------------------------------------------------

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        isError ? fundyRed : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // WARNING ITEM
  // --------------------------------------------------

  Widget _warningItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 22,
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
                    color: fundyBlack,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Delete Account',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: fundyBlack,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warning banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      fundyRed,
                      fundyDarkRed,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.delete_forever_rounded,
                      color: Colors.white,
                      size: 48,
                    ),
                    SizedBox(height: 15),
                    Text(
                      'We are sorry to see you go!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Deleting your professional account is a '
                          'serious action. Please review the information '
                          'below before proceeding.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                'What happens when you delete your account?',
                style: TextStyle(
                  color: fundyBlack,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 17),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFEEEEEE),
                  ),
                ),
                child: Column(
                  children: [
                    _warningItem(
                      icon: Icons.person_off_outlined,
                      title: 'Account access',
                      description:
                      'You will lose access to your professional '
                          'account and will be logged out.',
                    ),
                    _warningItem(
                      icon: Icons.home_repair_service_outlined,
                      title: 'Professional services',
                      description:
                      'Your published services may be removed or '
                          'made unavailable, depending on the server '
                          'deletion policy.',
                    ),
                    _warningItem(
                      icon: Icons.assignment_outlined,
                      title: 'Bookings and job history',
                      description:
                      'Your booking records and work history may '
                          'be affected. Records that must be retained '
                          'for legal or financial reasons may be kept.',
                    ),
                    _warningItem(
                      icon: Icons.payments_outlined,
                      title: 'Payments',
                      description:
                      'Please resolve any outstanding payments '
                          'or financial obligations before requesting '
                          'account deletion.',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Confirmation checkbox
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: confirmationChecked
                        ? fundyRed.withOpacity(0.5)
                        : Colors.grey.shade200,
                  ),
                ),
                child: CheckboxListTile(
                  value: confirmationChecked,
                  onChanged: isDeleting
                      ? null
                      : (value) {
                    setState(() {
                      confirmationChecked = value ?? false;
                    });
                  },
                  activeColor: fundyRed,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity:
                  ListTileControlAffinity.leading,
                  title: const Text(
                    'I understand the consequences',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: fundyBlack,
                    ),
                  ),
                  subtitle: const Text(
                    'I confirm that I want to permanently delete '
                        'my FundyList professional account.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // Delete button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: isDeleting
                      ? null
                      : _deleteAccount,
                  icon: isDeleting
                      ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons.delete_forever_rounded,
                  ),
                  label: Text(
                    isDeleting
                        ? 'Deleting Account...'
                        : 'Delete My Account',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fundyRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                    fundyRed.withOpacity(0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 13),

              const Center(
                child: Text(
                  'This action cannot be undone once processed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
              ),

              const SizedBox(height: 25),
            ],
          ),
        ),
      ),
    );
  }
}
