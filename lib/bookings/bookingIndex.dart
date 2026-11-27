import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';
import '../local_notification_service.dart';
import '../map_location_picker.dart';

const String bookingApiUrl =
    'https://hirabe.com/fundylist/clientBookings.php';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  bool isLoading = true;
  String selectedStatus = 'all';
  List<Map<String, dynamic>> bookings = [];

  final List<String> filters = [
    'all',
    'pending',
    'accepted',
    'completed',
    'cancelled',
    'rejected',
  ];

  @override
  void initState() {
    super.initState();
    loadBookings();
  }

  Future<int?> getClientId() async {
    final id = await SessionManager.getUserId();
    return int.tryParse(id.toString());
  }

  Future<Map<String, dynamic>> sendRequest(
      Map<String, dynamic> payload,
      ) async {
    final response = await http.post(
      Uri.parse(bookingApiUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid server response.');
    }

    return decoded;
  }

  Future<void> loadBookings() async {
    if (mounted) {
      setState(() => isLoading = true);
    }

    try {
      final clientId = await getClientId();

      if (clientId == null || clientId <= 0) {
        throw Exception('Please log in to view your bookings.');
      }

      final data = await sendRequest({
        'action': 'list',
        'client_id': clientId,
      });

      if (data['success'] == true) {
        final rows = data['bookings'] as List? ?? [];

        if (mounted) {
          setState(() {
            bookings = rows
                .map((item) => Map<String, dynamic>.from(item))
                .toList();
          });
        }
      } else {
        throw Exception(data['message'] ?? 'Unable to load bookings.');
      }
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> get filteredBookings {
    if (selectedStatus == 'all') return bookings;

    return bookings.where((booking) {
      return booking['booking_status']
          .toString()
          .toLowerCase() ==
          selectedStatus;
    }).toList();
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
        return Colors.green;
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

  Future<void> viewBooking(
      Map<String, dynamic> booking,
      ) async {
    final status = valueOf(booking, 'booking_status');

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Booking Details'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                detailRow(
                  'Reference',
                  valueOf(booking, 'booking_reference'),
                ),
                detailRow(
                  'Professional',
                  valueOf(booking, 'professional_name'),
                ),
                detailRow(
                  'Service',
                  'Service #${valueOf(booking, 'service_id')}',
                ),
                detailRow(
                  'Date',
                  valueOf(booking, 'booking_date'),
                ),
                detailRow(
                  'Time',
                  valueOf(booking, 'start_time'),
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
                  'Estimated price',
                  'KSh ${valueOf(booking, 'estimated_price')}',
                ),
                detailRow('Status', status.toUpperCase()),
                detailRow(
                  'Payment',
                  valueOf(booking, 'payment_status'),
                ),
                detailRow(
                  'Latitude',
                  valueOf(booking, 'location_latitude'),
                ),
                detailRow(
                  'Longitude',
                  valueOf(booking, 'location_longitude'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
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

  Future<void> cancelBooking(
      Map<String, dynamic> booking,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: const Text(
          'Are you sure you want to cancel this booking request?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final clientId = await getClientId();

      if (clientId == null) {
        showMessage('Please log in again.');
        return;
      }

      final data = await sendRequest({
        'action': 'cancel',
        'client_id': clientId,
        'booking_id': booking['id'],
      });

      if (data['success'] == true) {
        final id = int.tryParse(booking['id'].toString()) ?? 0;

        await LocalNotificationService.showBookingUpdate(
          bookingId: id,
          message: 'Your booking has been cancelled.',
        );

        showMessage('Booking cancelled successfully.');
        await loadBookings();
      } else {
        showMessage(data['message'] ?? 'Unable to cancel booking.');
      }
    } catch (e) {
      showMessage('Unable to cancel booking. Please try again.');
    }
  }

  Future<void> updateBooking(
      Map<String, dynamic> booking,
      ) async {
    final dateController = TextEditingController(
      text: valueOf(booking, 'booking_date', fallback: ''),
    );

    final descriptionController = TextEditingController(
      text: valueOf(booking, 'description', fallback: ''),
    );

    DateTime? selectedDate =
    DateTime.tryParse(dateController.text);

    TimeOfDay? selectedTime;

    final existingTime = valueOf(
      booking,
      'start_time',
      fallback: '09:00:00',
    );

    final timeParts = existingTime.split(':');

    if (timeParts.length >= 2) {
      selectedTime = TimeOfDay(
        hour: int.tryParse(timeParts[0]) ?? 9,
        minute: int.tryParse(timeParts[1]) ?? 0,
      );
    }

    MapLocation? newLocation;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Update Booking'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.calendar_month,
                        color: fundyRed,
                      ),
                      title: const Text('Booking date'),
                      subtitle: Text(
                        selectedDate == null
                            ? 'Select date'
                            : '${selectedDate!.year}-${selectedDate!.month.toString().padLeft(2, '0')}-${selectedDate!.day.toString().padLeft(2, '0')}',
                      ),
                      onTap: () async {
                        final now = DateTime.now();

                        final date = await showDatePicker(
                          context: context,
                          initialDate: selectedDate ??
                              now.add(const Duration(days: 1)),
                          firstDate: now,
                          lastDate: now.add(
                            const Duration(days: 365),
                          ),
                        );

                        if (date != null) {
                          setDialogState(() {
                            selectedDate = date;
                          });
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.access_time,
                        color: fundyRed,
                      ),
                      title: const Text('Booking time'),
                      subtitle: Text(
                        selectedTime?.format(context) ??
                            'Select time',
                      ),
                      onTap: () async {
                        final time = await showTimePicker(
                          context: context,
                          initialTime: selectedTime ??
                              TimeOfDay.now(),
                        );

                        if (time != null) {
                          setDialogState(() {
                            selectedTime = time;
                          });
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.location_on,
                        color: fundyRed,
                      ),
                      title: const Text('Service location'),
                      subtitle: Text(
                        newLocation?.address ??
                            valueOf(booking, 'location'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () async {
                        final location =
                        await Navigator.push<MapLocation>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                            const MapLocationPicker(),
                          ),
                        );

                        if (location != null) {
                          setDialogState(() {
                            newLocation = location;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Close'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (selectedDate == null ||
                        selectedTime == null) {
                      return;
                    }

                    Navigator.pop(dialogContext, true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fundyRed,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) {
      dateController.dispose();
      descriptionController.dispose();
      return;
    }

    final date = selectedDate!;
    final time = selectedTime!;

    final dateString =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final timeString =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

    final bookingDateTime = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    if (!bookingDateTime.isAfter(DateTime.now())) {
      showMessage('Please choose a future date and time.');
      dateController.dispose();
      descriptionController.dispose();
      return;
    }

    try {
      final clientId = await getClientId();

      if (clientId == null) {
        showMessage('Please log in again.');
        return;
      }

      final payload = <String, dynamic>{
        'action': 'update',
        'client_id': clientId,
        'booking_id': booking['id'],
        'booking_date': dateString,
        'start_time': timeString,
        'description': descriptionController.text.trim(),
      };

      if (newLocation != null) {
        payload['location'] = newLocation!.address;
        payload['location_latitude'] = newLocation!.latitude;
        payload['location_longitude'] = newLocation!.longitude;
      }

      final data = await sendRequest(payload);

      if (data['success'] == true) {
        final id = int.tryParse(booking['id'].toString()) ?? 0;

        await LocalNotificationService.showBookingUpdate(
          bookingId: id,
          message: 'Your booking details have been updated.',
        );

        showMessage('Booking updated successfully.');
        await loadBookings();
      } else {
        showMessage(data['message'] ?? 'Unable to update booking.');
      }
    } catch (e) {
      showMessage('Unable to update booking. Please try again.');
    } finally {
      dateController.dispose();
      descriptionController.dispose();
    }
  }

  Widget buildFilter(String filter) {
    final isSelected = selectedStatus == filter;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(
          filter[0].toUpperCase() + filter.substring(1),
        ),
        selected: isSelected,
        selectedColor: fundyRed,
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : fundyBlack,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) {
          setState(() => selectedStatus = filter);
        },
      ),
    );
  }

  Widget buildBookingCard(
      Map<String, dynamic> booking,
      ) {
    final status =
    valueOf(booking, 'booking_status').toLowerCase();

    final canManage = status == 'pending';

    final reference = valueOf(
      booking,
      'booking_reference',
      fallback: 'Booking #${booking['id']}',
    );

    final professional = valueOf(
      booking,
      'professional_name',
      fallback: 'Professional #${booking['professional_id']}',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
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
                    fontSize: 15,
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
                  status.toUpperCase(),
                  style: TextStyle(
                    color: statusColor(status),
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            professional,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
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
                  style: const TextStyle(fontSize: 13),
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
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                  style: const TextStyle(fontSize: 13),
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
          const Divider(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => viewBooking(booking),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('View'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: fundyBlack,
                ),
              ),
              if (canManage)
                OutlinedButton.icon(
                  onPressed: () => updateBooking(booking),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Update'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue,
                  ),
                ),
              if (canManage)
                OutlinedButton.icon(
                  onPressed: () => cancelBooking(booking),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: fundyRed,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleBookings = filteredBookings;

    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        title: const Text(
          'My Bookings',
          style: TextStyle(fontWeight: FontWeight.bold),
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
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
              vertical: 12,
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
                  ? ListView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 110),
                  Icon(
                    Icons.event_busy,
                    size: 65,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 14),
                  Center(
                    child: Text(
                      'No bookings found',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Your bookings will appear here.',
                      style: TextStyle(
                        color: Colors.grey,
                      ),
                    ),
                  ),
                ],
              )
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