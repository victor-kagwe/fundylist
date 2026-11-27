
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

class TrackRequest extends StatefulWidget {
  final int bookingId;
  final String? bookingReference;

  const TrackRequest({
    super.key,
    required this.bookingId,
    this.bookingReference,
  });

  @override
  State<TrackRequest> createState() => _TrackRequestState();
}

class _TrackRequestState extends State<TrackRequest> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/clientBookingActions.php';

  static const Color red = Color(0xFFE53935);
  static const Color black = Color(0xFF171717);

  Map<String, dynamic>? booking;
  bool loading = true;
  String? error;
  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();

    loadProgress();

    refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
          (_) {
        if (mounted) {
          loadProgress(showLoader: false);
        }
      },
    );
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> loadProgress({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final clientId = await SessionManager.getUserId();

      if (clientId == null || clientId <= 0) {
        throw Exception('Please log in again.');
      }

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'track',
          'client_id': clientId,
          'booking_id': widget.bookingId,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(
          data['message'] ?? 'Unable to retrieve booking progress.',
        );
      }

      if (data['booking'] is! Map) {
        throw Exception('Booking details were not returned.');
      }

      if (!mounted) return;

      setState(() {
        booking = Map<String, dynamic>.from(data['booking']);
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
        loading = false;
      });
    }
  }

  String text(String key, [String fallback = 'Not available']) {
    final result = booking?[key];

    if (result == null || result.toString().trim().isEmpty) {
      return fallback;
    }

    return result.toString();
  }

  String get status => text('booking_status', 'pending').toLowerCase();

  int get currentStep {
    switch (status) {
      case 'accepted':
        return 1;
      case 'confirmed':
        return 2;
      case 'in_progress':
        return 3;
      case 'completed':
        return 4;
      default:
        return 0;
    }
  }

  bool get stopped =>
      status == 'cancelled' || status == 'rejected';

  Color get statusColor {
    if (status == 'completed') return Colors.green;
    if (stopped) return Colors.red;
    if (status == 'in_progress') return Colors.blue;
    return Colors.orange.shade800;
  }

  Widget infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
              value,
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

  Widget bookingInfo() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text('service_name', 'Booked Service'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            infoRow(
              Icons.confirmation_number_outlined,
              'Reference',
              text(
                'booking_reference',
                widget.bookingReference ?? '#${widget.bookingId}',
              ),
            ),
            infoRow(
              Icons.person_outline,
              'Professional',
              text('professional_name', text('fullname')),
            ),
            infoRow(
              Icons.calendar_today,
              'Date',
              text('booking_date'),
            ),
            infoRow(
              Icons.access_time,
              'Start time',
              text('start_time'),
            ),
            infoRow(
              Icons.location_on_outlined,
              'Location',
              text('location'),
            ),
            infoRow(
              Icons.payments_outlined,
              'Estimated price',
              'KES ${text('estimated_price', '0.00')}',
            ),
            if (text('professional_notes', '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Professional notes: ${text('professional_notes')}',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget progressStep(
      int number,
      String title,
      String description,
      ) {
    final completed = !stopped && currentStep >= number;
    final active = !stopped && currentStep == number;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: completed ? Colors.green : Colors.grey.shade200,
                shape: BoxShape.circle,
                border: active ? Border.all(color: red, width: 3) : null,
              ),
              child: Icon(
                completed ? Icons.check : Icons.circle,
                size: completed ? 20 : 10,
                color: completed ? Colors.white : Colors.grey,
              ),
            ),
            if (number != 4)
              Container(
                width: 2,
                height: 43,
                color: completed ? Colors.green : Colors.grey.shade300,
              ),
          ],
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 27),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: completed ? black : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget progressCard() {
    if (stopped) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.cancel_outlined, color: Colors.red, size: 35),
              const SizedBox(height: 10),
              const Text(
                'Booking stopped',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Status: ${status.toUpperCase()}',
                style: const TextStyle(color: Colors.red),
              ),
              if (text('cancellation_reason', '').isNotEmpty)
                Text(text('cancellation_reason')),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Job Progress',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            progressStep(
              1,
              'Request Accepted',
              'The professional accepted your booking.',
            ),
            progressStep(
              2,
              'Booking Confirmed',
              'You confirmed that the job should proceed.',
            ),
            progressStep(
              3,
              'Work In Progress',
              'The professional has started working.',
            ),
            progressStep(
              4,
              'Completed',
              'The professional marked the job as completed.',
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
          'Track Request',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: red,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => loadProgress(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(
        child: CircularProgressIndicator(color: red),
      )
          : error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: red,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: loadProgress,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      )
          : RefreshIndicator(
        onRefresh: loadProgress,
        color: red,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Current Status',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            bookingInfo(),
            const SizedBox(height: 15),
            progressCard(),
            const SizedBox(height: 10),
            const Center(
              child: Text(
                'Progress refreshes automatically every 30 seconds.',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
