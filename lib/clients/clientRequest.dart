import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyBlack = Color(0xFF171717);

class ClientRequestPage extends StatefulWidget {
  const ClientRequestPage({super.key});

  @override
  State<ClientRequestPage> createState() => _ClientRequestPageState();
}

class _ClientRequestPageState extends State<ClientRequestPage> {
  static const String baseUrl =
      'https://hirabe.com/fundylist/';

  static const String clientIdKey = 'user_id';

  int? clientId;
  bool loading = true;

  List<dynamic> bookings = [];

  @override
  void initState() {
    super.initState();
    loadRequests();
  }

  Future<void> loadRequests() async {
    setState(() => loading = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      // Change this key to match SessionManager's actual storage key.
      final id = prefs.getInt(clientIdKey);

      if (id == null || id <= 0) {
        throw Exception('Client session not found. Please log in again.');
      }

      clientId = id;

      final uri = Uri.parse(
        '${baseUrl}getClientRequests.php?client_id=$id',
      );

      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 &&
          decoded['success'] == true) {
        bookings = decoded['data'] as List<dynamic>;
      } else {
        throw Exception(
          decoded['message'] ?? 'Unable to load requests.',
        );
      }
    } catch (e) {
      if (mounted) {
        _message(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> cancelRequest(Map<String, dynamic> booking) async {
    final bookingId = int.tryParse('${booking['id']}');

    if (clientId == null || bookingId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel request?'),
        content: const Text(
          'Are you sure you want to cancel this booking request?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep request'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.post(
        Uri.parse('${baseUrl}cancelClientRequest.php'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'client_id': clientId,
          'booking_id': bookingId,
          'cancellation_reason': 'Cancelled by client',
        }),
      ).timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 &&
          decoded['success'] == true) {
        _message('Booking request cancelled successfully.');
        await loadRequests();
      } else {
        throw Exception(
          decoded['message'] ?? 'Unable to cancel request.',
        );
      }
    } catch (e) {
      if (mounted) {
        _message(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> showBookingDetails(
      Map<String, dynamic> booking,
      ) async {
    final bookingId = int.tryParse('${booking['id']}');

    if (clientId == null || bookingId == null) return;

    try {
      final uri = Uri.parse(
        '${baseUrl}getClientRequestDetails.php'
            '?client_id=$clientId&booking_id=$bookingId',
      );

      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 ||
          decoded['success'] != true) {
        throw Exception(
          decoded['message'] ?? 'Unable to load booking details.',
        );
      }

      if (!mounted) return;

      final details = Map<String, dynamic>.from(decoded['data']);

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        builder: (context) => _detailsSheet(details),
      );
    } catch (e) {
      if (mounted) {
        _message(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Widget _detailsSheet(Map<String, dynamic> booking) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  height: 5,
                  width: 45,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Booking Details',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: fundyBlack,
                ),
              ),
              const SizedBox(height: 18),
              _detailRow('Reference', booking['booking_reference']),
              _detailRow('Booking ID', booking['id']),
              _detailRow('Date', booking['booking_date']),
              _detailRow('Start time', booking['start_time']),
              _detailRow('End time', booking['end_time']),
              _detailRow('Location', booking['location']),
              _detailRow('Description', booking['description']),
              _detailRow('Estimated price', booking['estimated_price']),
              _detailRow('Payment status', booking['payment_status']),
              _detailRow('Booking status', booking['booking_status']),
              _detailRow('Client notes', booking['client_notes']),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('CLOSE'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) {
    final text = value == null || value.toString().isEmpty
        ? 'Not provided'
        : value.toString();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: fundyBlack,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: fundyBlack,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _bookingCard(Map<String, dynamic> booking) {
    final reference =
        booking['booking_reference']?.toString() ?? 'Booking';

    final date = booking['booking_date']?.toString() ?? '';
    final time = booking['start_time']?.toString() ?? '';
    final location = booking['location']?.toString() ?? '';
    final price = booking['estimated_price']?.toString() ?? '0.00';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 15),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.receipt_long,
                  color: fundyRed,
                  size: 25,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    reference,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PENDING',
                    style: TextStyle(
                      color: Colors.deepOrange,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            _cardInfo(Icons.calendar_today, date),
            _cardInfo(Icons.access_time, time),
            if (location.isNotEmpty)
              _cardInfo(Icons.location_on_outlined, location),
            _cardInfo(Icons.payments_outlined, 'Estimated: $price'),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showBookingDetails(booking),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Details'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: fundyBlack,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => cancelRequest(booking),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardInfo(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(icon, size: 17, color: Colors.grey),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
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
          'My Booking Requests',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: loading ? null : loadRequests,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: loading
          ? const Center(
        child: CircularProgressIndicator(color: fundyRed),
      )
          : RefreshIndicator(
        onRefresh: loadRequests,
        color: fundyRed,
        child: bookings.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 130),
            Icon(
              Icons.inbox_outlined,
              size: 75,
              color: Colors.grey,
            ),
            SizedBox(height: 18),
            Center(
              child: Text(
                'No pending booking requests',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: fundyBlack,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Your new booking requests will appear here.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        )
            : ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            return _bookingCard(
              Map<String, dynamic>.from(bookings[index]),
            );
          },
        ),
      ),
    );
  }
}
