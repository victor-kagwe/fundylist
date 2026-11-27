
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

class CompleteTask extends StatefulWidget {
  const CompleteTask({super.key, required String bookingId});

  @override
  State<CompleteTask> createState() => _CompleteTaskState();
}

class _CompleteTaskState extends State<CompleteTask> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/professionalBookingActions.php';

  static const Color red = Color(0xFFE53935);
  static const Color darkRed = Color(0xFFC90012);

  bool loading = true;
  String? error;
  int? professionalId;

  List<Map<String, dynamic>> bookings = [];
  final Set<String> busyBookings = {};

  @override
  void initState() {
    super.initState();
    loadBookings();
  }

  String bookingId(Map<String, dynamic> booking) {
    return (booking['id'] ?? booking['booking_id'] ?? '').toString();
  }

  String value(
      Map<String, dynamic> booking,
      String key, [
        String fallback = 'Not provided',
      ]) {
    final result = booking[key];

    if (result == null || result.toString().trim().isEmpty) {
      return fallback;
    }

    return result.toString();
  }

  String money(dynamic amount) {
    final parsed = double.tryParse(amount?.toString() ?? '');
    if (parsed == null) return 'Not set';
    return 'KES ${parsed.toStringAsFixed(2)}';
  }

  Future<void> loadBookings() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final id = await SessionManager.getUserId();
      final role =
      (await SessionManager.getUserRole() ?? '').toLowerCase();

      if (id == null || id <= 0 || role != 'professional') {
        throw Exception('Please log in using your professional account.');
      }

      professionalId = id;

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'list_in_progress',
          'professional_id': id,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Unable to load active tasks.');
      }

      final results = (data['bookings'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        bookings = results;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
        loading = false;
      });
    }
  }

  Future<void> completeTask(Map<String, dynamic> booking) async {
    final id = bookingId(booking);

    if (id.isEmpty || professionalId == null) {
      showMessage('Booking ID is missing.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Complete this task?'),
        content: const Text(
          'Confirm that you have finished the work for this client.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not yet'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, complete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => busyBookings.add(id));

    try {
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'complete_task',
          'professional_id': professionalId,
          'booking_id': int.tryParse(id) ?? id,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Unable to complete task.');
      }

      if (!mounted) return;

      // Remove the completed job from the active list.
      setState(() {
        bookings.removeWhere((item) => bookingId(item) == id);
        busyBookings.remove(id);
      });

      showMessage('Task completed successfully.');

      // Prompt the professional to review the client.
      await showClientReviewDialog(booking);
    } catch (e) {
      if (!mounted) return;

      setState(() => busyBookings.remove(id));
      showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> showClientReviewDialog(
      Map<String, dynamic> booking,
      ) async {
    int rating = 5;
    final reviewController = TextEditingController();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Rate your client'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How was your experience working with '
                          '${value(booking, 'client_name', 'this client')}?',
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Your rating',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starNumber = index + 1;

                        return IconButton(
                          onPressed: submitting
                              ? null
                              : () {
                            setDialogState(() {
                              rating = starNumber;
                            });
                          },
                          icon: Icon(
                            starNumber <= rating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber.shade700,
                            size: 32,
                          ),
                        );
                      }),
                    ),
                    Center(
                      child: Text(
                        '$rating out of 5 stars',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Write a review',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reviewController,
                      enabled: !submitting,
                      maxLines: 4,
                      maxLength: 500,
                      decoration: InputDecoration(
                        hintText: 'Describe your experience with the client...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                    final review = reviewController.text.trim();

                    if (review.isEmpty) {
                      showMessage('Please write a short review.');
                      return;
                    }

                    setDialogState(() => submitting = true);

                    try {
                      final response = await http.post(
                        Uri.parse(apiUrl),
                        headers: {
                          'Content-Type': 'application/json',
                        },
                        body: jsonEncode({
                          'action': 'submit_review',
                          'professional_id': professionalId,
                          'booking_id':
                          int.tryParse(bookingId(booking)) ??
                              bookingId(booking),
                          'rating': rating,
                          'review': review,
                        }),
                      ).timeout(const Duration(seconds: 25));

                      final data = jsonDecode(response.body);

                      if (response.statusCode != 200 ||
                          data['success'] != true) {
                        throw Exception(
                          data['message'] ?? 'Unable to save review.',
                        );
                      }

                      if (!mounted) return;

                      Navigator.pop(dialogContext);
                      showMessage('Client review submitted. Thank you!');
                    } catch (e) {
                      setDialogState(() => submitting = false);

                      showMessage(
                        e.toString().replaceFirst('Exception: ', ''),
                      );
                    }
                  },
                  child: submitting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                      : const Text('Submit Review'),
                ),
              ],
            );
          },
        );
      },
    );

    reviewController.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget detailRow(IconData icon, String label, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: red, size: 18),
          const SizedBox(width: 10),
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget bookingCard(Map<String, dynamic> booking) {
    final id = bookingId(booking);
    final busy = busyBookings.contains(id);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    value(booking, 'service_name', 'Service booking'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'IN PROGRESS',
                    style: TextStyle(
                      color: Colors.blue.shade800,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            detailRow(
              Icons.person_outline,
              'Client',
              value(booking, 'client_name', 'Client'),
            ),
            detailRow(
              Icons.confirmation_number_outlined,
              'Reference',
              value(booking, 'booking_reference', '#$id'),
            ),
            detailRow(
              Icons.calendar_today,
              'Date',
              value(booking, 'booking_date'),
            ),
            detailRow(
              Icons.access_time,
              'Time',
              value(booking, 'start_time'),
            ),
            detailRow(
              Icons.location_on_outlined,
              'Location',
              value(booking, 'location'),
            ),
            detailRow(
              Icons.payments_outlined,
              'Estimated price',
              money(booking['estimated_price']),
            ),
            if (value(booking, 'description', '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  value(booking, 'description'),
                  style: const TextStyle(color: Colors.black54),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: busy
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(Icons.task_alt),
                label: Text(
                  busy ? 'Completing...' : 'Complete Task',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed:
                busy ? null : () => completeTask(booking),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          'Complete Tasks',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: red,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: loading ? null : loadBookings,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadBookings,
        color: red,
        child: loading
            ? const Center(
          child: CircularProgressIndicator(color: red),
        )
            : error != null
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            const Icon(
              Icons.error_outline,
              color: red,
              size: 50,
            ),
            const SizedBox(height: 15),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                error!,
                textAlign: TextAlign.center,
              ),
            ),
            Center(
              child: ElevatedButton(
                onPressed: loadBookings,
                child: const Text('Try Again'),
              ),
            ),
          ],
        )
            : bookings.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 110),
            Icon(
              Icons.task_alt,
              size: 60,
              color: Colors.grey,
            ),
            SizedBox(height: 15),
            Center(
              child: Text(
                'No tasks waiting for completion.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Jobs marked as in progress will appear here.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        )
            : ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'When you finish a job, mark it complete and review your client.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 15),
            ...bookings.map(bookingCard),
          ],
        ),
      ),
    );
  }
}
