
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';
import 'trackRequest.dart';

class ConfirmRequest extends StatefulWidget {
  const ConfirmRequest({super.key});

  @override
  State<ConfirmRequest> createState() => _ConfirmRequestState();
}

class _ConfirmRequestState extends State<ConfirmRequest> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/clientBookingActions.php';

  static const Color red = Color(0xFFE53935);
  static const Color darkRed = Color(0xFFC90012);
  static const Color black = Color(0xFF171717);

  bool loading = true;
  String? error;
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

  Future<void> loadBookings() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final clientId = await SessionManager.getUserId();
      final role = (await SessionManager.getUserRole() ?? '').toLowerCase();

      if (clientId == null || clientId <= 0 || role != 'client') {
        throw Exception('Please log in using your client account.');
      }

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'list',
          'client_id': clientId,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Unable to load bookings.');
      }

      final List<Map<String, dynamic>> results =
      (data['bookings'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((booking) {
        final status =
        (booking['booking_status'] ?? '').toString().toLowerCase();

        return status == 'accepted' || status == 'confirmed';
      }).toList();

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

  Future<void> updateBooking(
      Map<String, dynamic> booking,
      String action,
      ) async {
    final id = bookingId(booking);

    if (id.isEmpty) {
      showMessage('Booking ID is missing.');
      return;
    }

    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          action == 'confirm' ? 'Confirm Job' : 'Cancel Job',
        ),
        content: Text(
          action == 'confirm'
              ? 'Are you sure you want to confirm this job?'
              : 'Are you sure you want to cancel this booking?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go Back'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: action == 'confirm' ? red : darkRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action == 'confirm' ? 'Confirm' : 'Cancel Job'),
          ),
        ],
      ),
    );

    if (accepted != true) return;

    setState(() => busyBookings.add(id));

    try {
      final clientId = await SessionManager.getUserId();

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': action,
          'client_id': clientId,
          'booking_id': int.tryParse(id) ?? id,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Booking update failed.');
      }

      if (!mounted) return;

      showMessage(data['message'] ??
          (action == 'confirm'
              ? 'Booking confirmed successfully.'
              : 'Booking cancelled successfully.'));

      await loadBookings();
    } catch (e) {
      if (!mounted) return;

      setState(() => busyBookings.remove(id));

      showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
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
    final status =
    value(booking, 'booking_status').toLowerCase();

    final isConfirmed = status == 'confirmed';
    final busy = busyBookings.contains(id);

    final service = value(booking, 'service_name', 'Service');

    final professional = value(
      booking,
      'professional_name',
      value(booking, 'fullname', 'Professional'),
    );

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
                    service,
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
                    color: isConfirmed
                        ? Colors.green.shade50
                        : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isConfirmed ? 'CONFIRMED' : 'ACCEPTED',
                    style: TextStyle(
                      color: isConfirmed
                          ? Colors.green.shade800
                          : Colors.orange.shade900,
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
              'Professional',
              professional,
            ),

            detailRow(
              Icons.confirmation_number_outlined,
              'Reference',
              value(
                booking,
                'booking_reference',
                '#$id',
              ),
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

            const SizedBox(height: 15),

            if (isConfirmed)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.location_searching),
                  label: const Text('Track Progress'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: black,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrackRequest(
                          bookingId: int.tryParse(id) ?? 0,
                          bookingReference:
                          value(booking, 'booking_reference', ''),
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => updateBooking(booking, 'cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: darkRed,
                        side: const BorderSide(color: darkRed),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: busy
                          ? null
                          : () => updateBooking(booking, 'confirm'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: red,
                        foregroundColor: Colors.white,
                      ),
                      child: busy
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                          : const Text('Confirm Job'),
                    ),
                  ),
                ],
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
          'Confirm Requests',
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
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  error!,
                  textAlign: TextAlign.center,
                ),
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
              Icons.event_available,
              size: 60,
              color: Colors.grey,
            ),
            SizedBox(height: 15),
            Center(
              child: Text(
                'No accepted or confirmed jobs yet.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Pull down to refresh.',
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
              'Review jobs accepted by professionals.',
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
