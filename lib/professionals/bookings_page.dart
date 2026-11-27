
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const String bookingApiUrl =
    'https://hirabe.com/fundylist/bookings.php';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class ProfessionalBookingsPage extends StatefulWidget {
  final String? initialStatus;

  const ProfessionalBookingsPage({
    super.key,
    this.initialStatus,
  });

  @override
  State<ProfessionalBookingsPage> createState() =>
      _ProfessionalBookingsPageState();
}

class _ProfessionalBookingsPageState
    extends State<ProfessionalBookingsPage> {
  bool isLoading = true;
  bool isUpdating = false;

  String selectedStatus = 'all';

  int? professionalId;

  List<Map<String, dynamic>> bookings = [];

  final List<String> filters = [
    'all',
    'pending',
    'accepted',
    'confirmed',
    'in_progress',
    'completed',
    'rejected',
    'cancelled',
  ];

  @override
  void initState() {
    super.initState();

    selectedStatus = widget.initialStatus ?? 'all';

    loadBookings();
  }

  // --------------------------------------------------
  // PROFESSIONAL SESSION
  // --------------------------------------------------

  Future<int?> getProfessionalId() async {
    final id = await SessionManager.getUserId();

    if (id == null) return null;

    return int.tryParse(id.toString());
  }

  // --------------------------------------------------
  // API REQUEST
  // --------------------------------------------------

  Future<Map<String, dynamic>> sendGetRequest(
      Map<String, String> parameters,
      ) async {
    final uri = Uri.parse(bookingApiUrl).replace(
      queryParameters: parameters,
    );

    final response = await http.get(
      uri,
      headers: const {
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 25));

    if (response.statusCode != 200) {
      throw Exception(
        'Server error: ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid server response.');
    }

    return decoded;
  }

  Future<Map<String, dynamic>> sendPostRequest(
      Map<String, dynamic> payload,
      ) async {
    final response = await http.post(
      Uri.parse(bookingApiUrl),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 25));

    if (response.statusCode != 200) {
      throw Exception(
        'Server error: ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid server response.');
    }

    return decoded;
  }

  // --------------------------------------------------
  // LOAD PROFESSIONAL BOOKINGS
  // --------------------------------------------------

  Future<void> loadBookings() async {
    if (mounted) {
      setState(() {
        isLoading = true;
      });
    }

    try {
      final id = await getProfessionalId();

      if (id == null || id <= 0) {
        throw Exception(
          'Please log in to view your bookings.',
        );
      }

      professionalId = id;

      final parameters = <String, String>{
        'action': 'list',
      };

      if (selectedStatus != 'all') {
        parameters['status'] = selectedStatus;
      }

      final data = await sendGetRequest(parameters);

      if (data['success'] != true) {
        throw Exception(
          data['message'] ?? 'Unable to load bookings.',
        );
      }

      final rows = data['bookings'] as List? ?? [];

      final loadedBookings = rows
          .where((item) => item is Map)
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      if (!mounted) return;

      setState(() {
        bookings = loadedBookings;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  // --------------------------------------------------
  // FILTER BOOKINGS
  // --------------------------------------------------

  List<Map<String, dynamic>> get filteredBookings {
    if (selectedStatus == 'all') {
      return bookings;
    }

    return bookings.where((booking) {
      return valueOf(
        booking,
        'booking_status',
        fallback: '',
      ).toLowerCase() ==
          selectedStatus;
    }).toList();
  }

  // --------------------------------------------------
  // HELPERS
  // --------------------------------------------------

  String valueOf(
      Map<String, dynamic> booking,
      String key, {
        String fallback = 'Not provided',
      }) {
    final value = booking[key];

    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }

    return value.toString();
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

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'confirmed':
        return Colors.green;

      case 'in_progress':
        return Colors.deepOrange;

      case 'completed':
        return Colors.blue;

      case 'cancelled':
        return Colors.grey;

      case 'rejected':
        return Colors.red;

      case 'pending':
      default:
        return Colors.orange;
    }
  }

  String formatStatus(String status) {
    return status
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
          ? word
          : '${word[0].toUpperCase()}${word.substring(1)}',
    )
        .join(' ');
  }

  // --------------------------------------------------
  // BOOKING DETAILS
  // --------------------------------------------------

  Future<void> viewBooking(
      Map<String, dynamic> booking,
      ) async {
    final status = valueOf(
      booking,
      'booking_status',
    );

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Booking Details',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                detailRow(
                  'Booking Reference',
                  valueOf(booking, 'booking_reference'),
                ),
                detailRow(
                  'Client',
                  valueOf(
                    booking,
                    'client_name',
                    fallback:
                    'Client #${valueOf(booking, 'client_id')}',
                  ),
                ),
                detailRow(
                  'Client Phone',
                  valueOf(booking, 'client_phone'),
                ),
                detailRow(
                  'Service',
                  'Service #${valueOf(booking, 'service_id')}',
                ),
                detailRow(
                  'Booking Date',
                  valueOf(booking, 'booking_date'),
                ),
                detailRow(
                  'Start Time',
                  valueOf(booking, 'start_time'),
                ),
                detailRow(
                  'End Time',
                  valueOf(booking, 'end_time'),
                ),
                detailRow(
                  'Location',
                  valueOf(booking, 'location'),
                ),
                detailRow(
                  'Description',
                  valueOf(booking, 'description'),
                ),
                detailRow(
                  'Estimated Price',
                  'KSh ${valueOf(booking, 'estimated_price')}',
                ),
                detailRow(
                  'Final Price',
                  'KSh ${valueOf(booking, 'final_price')}',
                ),
                detailRow(
                  'Booking Status',
                  formatStatus(status),
                ),
                detailRow(
                  'Payment Status',
                  valueOf(booking, 'payment_status'),
                ),
                detailRow(
                  'Client Notes',
                  valueOf(booking, 'client_notes'),
                ),
                detailRow(
                  'Professional Notes',
                  valueOf(booking, 'professional_notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text(
                'Close',
                style: TextStyle(color: fundyRed),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: fundyBlack,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PROFESSIONAL BOOKING STATUS ACTIONS
  // --------------------------------------------------

  Future<void> updateBookingStatus(
      Map<String, dynamic> booking,
      String newStatus,
      ) async {
    final bookingId = int.tryParse(
      booking['id']?.toString() ?? '',
    );

    if (bookingId == null) {
      showMessage('Invalid booking ID.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            '${formatStatus(newStatus)} Booking?',
          ),
          content: Text(
            'Are you sure you want to change this booking to '
                '${formatStatus(newStatus)}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    if (!mounted) return;

    setState(() {
      isUpdating = true;
    });

    try {
      final data = await sendPostRequest({
        'action': 'status',
        'booking_id': bookingId,
        'booking_status': newStatus,
      });

      if (data['success'] == true) {
        showMessage(
          'Booking ${formatStatus(newStatus).toLowerCase()} successfully.',
        );

        await loadBookings();
      } else {
        showMessage(
          data['message'] ?? 'Unable to update booking.',
        );
      }
    } catch (e) {
      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          isUpdating = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // STATUS ACTION BUTTONS
  // --------------------------------------------------

  List<Widget> bookingActions(
      Map<String, dynamic> booking,
      ) {
    final status = valueOf(
      booking,
      'booking_status',
      fallback: '',
    ).toLowerCase();

    final actions = <Widget>[];

    if (status == 'pending') {
      actions.add(
        ElevatedButton.icon(
          onPressed: isUpdating
              ? null
              : () => updateBookingStatus(
            booking,
            'accepted',
          ),
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Accept'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
      );

      actions.add(
        OutlinedButton.icon(
          onPressed: isUpdating
              ? null
              : () => updateBookingStatus(
            booking,
            'rejected',
          ),
          icon: const Icon(Icons.close, size: 16),
          label: const Text('Reject'),
          style: OutlinedButton.styleFrom(
            foregroundColor: fundyRed,
          ),
        ),
      );
    }

    if (status == 'accepted') {
      actions.add(
        ElevatedButton.icon(
          onPressed: isUpdating
              ? null
              : () => updateBookingStatus(
            booking,
            'confirmed',
          ),
          icon: const Icon(Icons.verified, size: 16),
          label: const Text('Confirm'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    if (status == 'confirmed') {
      actions.add(
        ElevatedButton.icon(
          onPressed: isUpdating
              ? null
              : () => updateBookingStatus(
            booking,
            'in_progress',
          ),
          icon: const Icon(Icons.play_arrow, size: 16),
          label: const Text('Start Project'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepOrange,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    if (status == 'in_progress') {
      actions.add(
        ElevatedButton.icon(
          onPressed: isUpdating
              ? null
              : () => updateBookingStatus(
            booking,
            'completed',
          ),
          icon: const Icon(Icons.task_alt, size: 16),
          label: const Text('Complete'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    return actions;
  }

  // --------------------------------------------------
  // FILTER CHIP
  // --------------------------------------------------

  Widget buildFilter(String filter) {
    final isSelected = selectedStatus == filter;

    final label = filter == 'all'
        ? 'All'
        : formatStatus(filter);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: fundyRed,
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : fundyBlack,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        onSelected: (_) {
          setState(() {
            selectedStatus = filter;
          });

          loadBookings();
        },
      ),
    );
  }

  // --------------------------------------------------
  // BOOKING CARD
  // --------------------------------------------------

  Widget buildBookingCard(
      Map<String, dynamic> booking,
      ) {
    final status = valueOf(
      booking,
      'booking_status',
      fallback: 'pending',
    ).toLowerCase();

    final reference = valueOf(
      booking,
      'booking_reference',
      fallback: 'Booking #${booking['id']}',
    );

    final clientName = valueOf(
      booking,
      'client_name',
      fallback: 'Client #${booking['client_id']}',
    );

    final actions = bookingActions(booking);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reference,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: fundyBlack,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor(status).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  formatStatus(status).toUpperCase(),
                  style: TextStyle(
                    color: statusColor(status),
                    fontWeight: FontWeight.bold,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),

          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: fundyRed,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      valueOf(
                        booking,
                        'client_phone',
                        fallback: 'Client contact unavailable',
                      ),
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              const Icon(
                Icons.calendar_today,
                size: 15,
                color: fundyRed,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  valueOf(booking, 'booking_date'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const Icon(
                Icons.access_time,
                size: 15,
                color: fundyRed,
              ),
              const SizedBox(width: 6),
              Text(
                valueOf(booking, 'start_time'),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on,
                size: 16,
                color: fundyRed,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  valueOf(booking, 'location'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            'Estimated price: KSh ${valueOf(booking, 'estimated_price', fallback: '0.00')}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: fundyRed,
            ),
          ),

          const Divider(height: 25),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => viewBooking(booking),
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 17,
                ),
                label: const Text('View Details'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: fundyBlack,
                ),
              ),
              ...actions,
            ],
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget emptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 100),
        Icon(
          Icons.event_busy,
          size: 65,
          color: Colors.grey.shade400,
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'No bookings found',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            selectedStatus == 'all'
                ? 'New client bookings will appear here.'
                : 'There are no ${formatStatus(selectedStatus).toLowerCase()} bookings.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.grey,
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // MAIN BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final visibleBookings = filteredBookings;

    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        title: const Text(
          'Professional Bookings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: loadBookings,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh bookings',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
              vertical: 13,
              horizontal: 12,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filters.map(buildFilter).toList(),
              ),
            ),
          ),

          Expanded(
            child: isLoading
                ? const Center(
              child: CircularProgressIndicator(
                color: fundyRed,
              ),
            )
                : RefreshIndicator(
              onRefresh: loadBookings,
              color: fundyRed,
              child: visibleBookings.isEmpty
                  ? emptyState()
                  : ListView.builder(
                physics:
                const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: visibleBookings.length,
                itemBuilder: (context, index) {
                  return buildBookingCard(
                    visibleBookings[index],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
