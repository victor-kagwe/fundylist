import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const Color requestRed = Color(0xFFE53935);
const Color requestDarkRed = Color(0xFFC90012);
const Color requestBlack = Color(0xFF171717);
const Color requestBackground = Color(0xFFF7F7F9);

class ProfessionalRequestsPage extends StatefulWidget {
  const ProfessionalRequestsPage({super.key});

  @override
  State<ProfessionalRequestsPage> createState() =>
      _ProfessionalRequestsPageState();
}

class _ProfessionalRequestsPageState
    extends State<ProfessionalRequestsPage> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/professionalRequests.php';

  int? professionalId;
  bool isLoading = true;
  bool isUpdating = false;
  String? errorMessage;

  String selectedFilter = 'pending';

  List<Map<String, dynamic>> bookings = [];

  int get pendingCount => bookings
      .where((b) => _status(b) == 'pending')
      .length;

  int get acceptedCount => bookings
      .where((b) => _status(b) == 'accepted')
      .length;

  int get rejectedCount => bookings
      .where((b) => _status(b) == 'rejected')
      .length;

  List<Map<String, dynamic>> get filteredBookings {
    if (selectedFilter == 'all') return bookings;

    return bookings
        .where((booking) => _status(booking) == selectedFilter)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    loadRequests();
  }

  String _status(Map<String, dynamic> booking) {
    return (booking['booking_status'] ?? 'pending')
        .toString()
        .toLowerCase()
        .trim();
  }

  int? _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  Future<void> loadRequests() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final isProfessional = await SessionManager.isProfessional();

      if (!isProfessional) {
        throw Exception(
          'This page is only available to professional accounts.',
        );
      }

      final id = await SessionManager.getUserId();

      if (id == null || id <= 0) {
        throw Exception('Your professional session could not be verified.');
      }

      professionalId = id;

      final response = await http.get(
        Uri.parse('$apiUrl?professional_id=$id'),
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned status ${response.statusCode}.',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to load booking requests.'
              : 'Invalid server response.',
        );
      }

      final rawData = decoded['data'];

      if (rawData is! List) {
        throw Exception('The server returned an invalid bookings list.');
      }

      final loaded = rawData
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        bookings = loaded;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> updateBookingStatus(
      Map<String, dynamic> booking,
      String newStatus,
      ) async {
    if (isUpdating) return;

    final bookingId = _toInt(booking['id']);
    final id = professionalId;

    if (bookingId == null || id == null) {
      _showMessage('Invalid booking information.');
      return;
    }

    if (_status(booking) != 'pending') {
      _showMessage('Only pending bookings can be updated.');
      return;
    }

    final actionText =
    newStatus == 'accepted' ? 'accept' : 'reject';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            newStatus == 'accepted'
                ? 'Accept booking?'
                : 'Reject booking?',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: requestBlack,
            ),
          ),
          content: Text(
            'Are you sure you want to $actionText this booking request?',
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
                backgroundColor: newStatus == 'accepted'
                    ? const Color(0xFF168653)
                    : requestRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: Text(
                newStatus == 'accepted' ? 'ACCEPT' : 'REJECT',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => isUpdating = true);

    try {
      final response = await http
          .post(
        Uri.parse(apiUrl),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'action': 'update_status',
          'professional_id': id,
          'booking_id': bookingId,
          'booking_status': newStatus,
        }),
      )
          .timeout(const Duration(seconds: 25));

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 ||
          decoded is! Map ||
          decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to update this booking.'
              : 'Invalid server response.',
        );
      }

      if (!mounted) return;

      _showMessage(
        newStatus == 'accepted'
            ? 'Booking accepted successfully.'
            : 'Booking rejected successfully.',
      );

      await loadRequests();
    } catch (e) {
      if (mounted) {
        _showMessage(
          e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isUpdating = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: requestBlack,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  String _formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Date not provided';
    }

    try {
      final date = DateTime.parse(value.toString());
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];

      return '${date.day} ${months[date.month - 1]} ${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  String _formatTime(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not specified';
    }

    final raw = value.toString();
    final parts = raw.split(':');

    if (parts.length < 2) return raw;

    final hour = int.tryParse(parts[0]);
    final minute = parts[1];

    if (hour == null) return raw;

    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:$minute $period';
  }

  String _money(dynamic value) {
    final amount = double.tryParse(value?.toString() ?? '') ?? 0;
    return 'KSh ${amount.toStringAsFixed(2)}';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
      case 'confirmed':
        return const Color(0xFF168653);
      case 'rejected':
      case 'cancelled':
        return requestRed;
      case 'completed':
        return const Color(0xFF3867C8);
      case 'in_progress':
        return const Color(0xFFB7791F);
      default:
        return const Color(0xFFB7791F);
    }
  }

  String _prettyStatus(String status) {
    if (status.isEmpty) return 'Pending';

    return status
        .split('_')
        .map((word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  Widget _statusChip(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        _prettyStatus(status),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _summaryCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 15,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 20),
                Text(
                  count.toString(),
                  style: const TextStyle(
                    color: requestBlack,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterButton(String value, String label) {
    final selected = selectedFilter == value;

    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () {
        setState(() => selectedFilter = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: selected ? requestRed : Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? requestRed : Colors.grey.shade200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.black54,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _bookingCard(Map<String, dynamic> booking) {
    final status = _status(booking);
    final isPending = status == 'pending';

    final reference =
        booking['booking_reference']?.toString() ?? 'Booking';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: requestRed.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.assignment_outlined,
                  color: requestRed,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: requestBlack,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Client ID: ${booking['client_id'] ?? '—'}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _statusChip(status),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _detailLine(
                  Icons.calendar_today_outlined,
                  _formatDate(booking['booking_date']),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _detailLine(
                  Icons.access_time_rounded,
                  _formatTime(booking['start_time']),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _detailLine(
            Icons.location_on_outlined,
            (booking['location'] ?? 'Location not provided').toString(),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              const Text(
                'Estimated price',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Text(
                _money(booking['estimated_price']),
                style: const TextStyle(
                  color: requestBlack,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _showBookingDetails(booking),
                  icon: const Icon(
                    Icons.visibility_outlined,
                    size: 17,
                  ),
                  label: const Text('View details'),
                  style: TextButton.styleFrom(
                    foregroundColor: requestBlack,
                  ),
                ),
              ),
              if (isPending) ...[
                const SizedBox(width: 7),
                Expanded(
                  child: OutlinedButton(
                    onPressed: isUpdating
                        ? null
                        : () => updateBookingStatus(
                      booking,
                      'rejected',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: requestRed,
                      side: const BorderSide(color: requestRed),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: const Text(
                      'Reject',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isUpdating
                        ? null
                        : () => updateBookingStatus(
                      booking,
                      'accepted',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF168653),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: const Text(
                      'Accept',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 15, color: requestRed),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  void _showBookingDetails(Map<String, dynamic> booking) {
    final status = _status(booking);
    final description =
    (booking['description'] ?? '').toString().trim();
    final clientNotes =
    (booking['client_notes'] ?? '').toString().trim();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(25),
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 15, 22, 25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Booking details',
                          style: TextStyle(
                            color: requestBlack,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      _statusChip(status),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _detailTile(
                    'Booking reference',
                    booking['booking_reference']?.toString() ?? '—',
                  ),
                  _detailTile(
                    'Client ID',
                    booking['client_id']?.toString() ?? '—',
                  ),
                  _detailTile(
                    'Service ID',
                    booking['service_id']?.toString() ?? '—',
                  ),
                  _detailTile(
                    'Booking date',
                    _formatDate(booking['booking_date']),
                  ),
                  _detailTile(
                    'Start time',
                    _formatTime(booking['start_time']),
                  ),
                  _detailTile(
                    'End time',
                    _formatTime(booking['end_time']),
                  ),
                  _detailTile(
                    'Location',
                    booking['location']?.toString() ?? 'Not provided',
                  ),
                  _detailTile(
                    'Estimated price',
                    _money(booking['estimated_price']),
                  ),
                  _detailTile(
                    'Final price',
                    booking['final_price'] == null
                        ? 'Not set'
                        : _money(booking['final_price']),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Work description',
                      style: TextStyle(
                        color: requestBlack,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 7),
                    _detailParagraph(description),
                  ],
                  if (clientNotes.isNotEmpty) ...[
                    const SizedBox(height: 15),
                    const Text(
                      'Client notes',
                      style: TextStyle(
                        color: requestBlack,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 7),
                    _detailParagraph(clientNotes),
                  ],
                  const SizedBox(height: 20),
                  if (status == 'pending')
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isUpdating
                                ? null
                                : () {
                              Navigator.pop(sheetContext);
                              updateBookingStatus(
                                booking,
                                'rejected',
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: requestRed,
                              side: const BorderSide(color: requestRed),
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                            child: const Text('Reject request'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isUpdating
                                ? null
                                : () {
                              Navigator.pop(sheetContext);
                              updateBookingStatus(
                                booking,
                                'accepted',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF168653),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                            child: const Text('Accept request'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _detailTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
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
                color: requestBlack,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailParagraph(String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: requestBackground,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 13,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _emptyState() {
    final isPending = selectedFilter == 'pending';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 90,
              width: 90,
              decoration: BoxDecoration(
                color: requestRed.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPending
                    ? Icons.inbox_outlined
                    : Icons.assignment_turned_in_outlined,
                color: requestRed,
                size: 43,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isPending
                  ? 'No pending requests'
                  : 'No ${selectedFilter == 'all' ? '' : selectedFilter} bookings found',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: requestBlack,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'New booking requests from clients will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 17),
            OutlinedButton.icon(
              onPressed: loadRequests,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: requestRed,
                side: const BorderSide(color: requestRed),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: requestRed),
      );
    }

    if (errorMessage != null && bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                color: requestRed,
                size: 48,
              ),
              const SizedBox(height: 14),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 17),
              ElevatedButton.icon(
                onPressed: loadRequests,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: requestRed,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final visible = filteredBookings;

    return RefreshIndicator(
      color: requestRed,
      onRefresh: loadRequests,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(17, 17, 17, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(21),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [requestRed, requestDarkRed],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BOOKING MANAGEMENT',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Your Requests',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '$pendingCount requests waiting for your response',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 60,
                  width: 60,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.17),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.event_note_rounded,
                    color: Colors.white,
                    size: 31,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              _summaryCard(
                title: 'Pending',
                count: pendingCount,
                icon: Icons.hourglass_top_rounded,
                color: const Color(0xFFB7791F),
              ),
              const SizedBox(width: 10),
              _summaryCard(
                title: 'Accepted',
                count: acceptedCount,
                icon: Icons.check_circle_outline_rounded,
                color: const Color(0xFF168653),
              ),
              const SizedBox(width: 10),
              _summaryCard(
                title: 'Rejected',
                count: rejectedCount,
                icon: Icons.cancel_outlined,
                color: requestRed,
              ),
            ],
          ),
          const SizedBox(height: 23),
          const Text(
            'Booking requests',
            style: TextStyle(
              color: requestBlack,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 13),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterButton('pending', 'Pending'),
                const SizedBox(width: 8),
                _filterButton('accepted', 'Accepted'),
                const SizedBox(width: 8),
                _filterButton('rejected', 'Rejected'),
                const SizedBox(width: 8),
                _filterButton('all', 'All'),
              ],
            ),
          ),
          const SizedBox(height: 17),
          if (visible.isEmpty)
            SizedBox(
              height: 300,
              child: _emptyState(),
            )
          else
            ...visible.map(_bookingCard),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: requestBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: requestBlack,
        elevation: 0,
        title: const Text(
          'Booking Requests',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh requests',
            onPressed: isLoading ? null : loadRequests,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: _buildBody(),
    );
  }
}
