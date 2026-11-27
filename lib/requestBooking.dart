import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';
import '../local_notification_service.dart';
import 'map_location_picker.dart';
import 'bookings/bookingIndex.dart';

const String fundyBaseUrl = 'https://hirabe.com/fundylist/';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class RequestBookingPage extends StatefulWidget {
  final int professionalId;
  final int serviceId;
  final double estimatedPrice;

  const RequestBookingPage({
    super.key,
    required this.professionalId,
    required this.serviceId,
    this.estimatedPrice = 0,
  });

  @override
  State<RequestBookingPage> createState() =>
      _RequestBookingPageState();
}

class _RequestBookingPageState extends State<RequestBookingPage> {
  final TextEditingController descriptionController =
  TextEditingController();

  DateTime? selectedDate;
  TimeOfDay? selectedTime;
  MapLocation? selectedLocation;

  bool isSubmitting = false;

  @override
  void dispose() {
    descriptionController.dispose();
    super.dispose();
  }

  // Select booking date.
  Future<void> chooseDate() async {
    final now = DateTime.now();

    final result = await showDatePicker(
      context: context,
      initialDate: selectedDate ??
          now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: fundyRed,
              onPrimary: Colors.white,
              onSurface: fundyBlack,
            ),
          ),
          child: child!,
        );
      },
    );

    if (result != null && mounted) {
      setState(() => selectedDate = result);
    }
  }

  // Select booking time.
  Future<void> chooseTime() async {
    final result = await showTimePicker(
      context: context,
      initialTime: selectedTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: fundyRed,
              onPrimary: Colors.white,
              onSurface: fundyBlack,
            ),
          ),
          child: child!,
        );
      },
    );

    if (result != null && mounted) {
      setState(() => selectedTime = result);
    }
  }

  // Select service location.
  Future<void> chooseLocation() async {
    final result = await Navigator.push<MapLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => const MapLocationPicker(),
      ),
    );

    if (result != null && mounted) {
      setState(() => selectedLocation = result);
    }
  }

  String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$hour:$minute:00';
  }

  // Check that the selected booking date and time are in the future.
  bool isDateTimeInFuture() {
    if (selectedDate == null || selectedTime == null) {
      return false;
    }

    final bookingDateTime = DateTime(
      selectedDate!.year,
      selectedDate!.month,
      selectedDate!.day,
      selectedTime!.hour,
      selectedTime!.minute,
    );

    return bookingDateTime.isAfter(DateTime.now());
  }

  // Submit booking to the server.
  Future<void> submitBooking() async {
    if (isSubmitting) return;

    final userId = await SessionManager.getUserId();
    final clientId = int.tryParse(userId.toString());

    if (!mounted) return;

    if (clientId == null || clientId <= 0) {
      showMessage('Please log in before making a booking.');
      return;
    }

    if (selectedDate == null || selectedTime == null) {
      showMessage('Please select your booking date and time.');
      return;
    }

    if (!isDateTimeInFuture()) {
      showMessage('Please select a future date and time.');
      return;
    }

    if (selectedLocation == null) {
      showMessage('Please select your service location on the map.');
      return;
    }

    if (descriptionController.text.trim().isEmpty) {
      showMessage('Please describe the service you need.');
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final response = await http
          .post(
        Uri.parse('${fundyBaseUrl}requestBooking.php'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'client_id': clientId,
          'professional_id': widget.professionalId,
          'service_id': widget.serviceId,
          'booking_date': formatDate(selectedDate!),
          'start_time': formatTime(selectedTime!),
          'location': selectedLocation!.address,
          'location_latitude': selectedLocation!.latitude,
          'location_longitude': selectedLocation!.longitude,
          'description': descriptionController.text.trim(),
          'estimated_price': widget.estimatedPrice,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw const FormatException(
          'The server returned an invalid response.',
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Unexpected server response.',
        );
      }

      final data = decoded;

      // Only notify when the server confirms successful booking.
      if (response.statusCode == 200 &&
          data['success'] == true) {
        final bookingId = int.tryParse(
          data['booking_id']?.toString() ?? '',
        ) ??
            0;

        final reference =
            data['booking_reference']?.toString() ?? '';

        // Show confirmation in the app.
        showMessage(
          'Your booking has been submitted successfully.',
        );

        // LOCAL NOTIFICATION: successful booking.
        try {
          await LocalNotificationService.showBookingSuccess(
            bookingId: bookingId,
            reference: reference,
          );
        } catch (e) {
          debugPrint('Booking notification error: $e');
        }

        if (!mounted) return;

        // Navigate to the bookings page.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const BookingPage(),
          ),
        );
      } else {
        showMessage(
          data['message']?.toString() ??
              'Unable to submit booking. Please try again.',
        );
      }
    } on FormatException catch (e) {
      if (!mounted) return;
      showMessage(e.message);
    } catch (e) {
      debugPrint('Booking submission error: $e');

      if (!mounted) return;

      showMessage('Connection error. Please try again.');
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  // Display messages.
  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: fundyBlack,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Reusable section container.
  Widget buildSection({
    required String title,
    required Widget child,
    IconData? icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: fundyRed, size: 20),
                const SizedBox(width: 8),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: fundyBlack,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  // Reusable selection tile.
  Widget buildSelectionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isSubmitting ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: fundyGrey,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: fundyRed),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: fundyBlack,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Request Booking',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Booking schedule.
              buildSection(
                title: 'Booking Schedule',
                icon: Icons.calendar_month,
                child: Column(
                  children: [
                    buildSelectionTile(
                      icon: Icons.calendar_today,
                      title: 'Booking date',
                      subtitle: selectedDate == null
                          ? 'Choose your preferred date'
                          : formatDate(selectedDate!),
                      onTap: chooseDate,
                    ),
                    const SizedBox(height: 10),
                    buildSelectionTile(
                      icon: Icons.access_time,
                      title: 'Booking time',
                      subtitle: selectedTime == null
                          ? 'Choose your preferred time'
                          : selectedTime!.format(context),
                      onTap: chooseTime,
                    ),
                  ],
                ),
              ),

              // Service location.
              buildSection(
                title: 'Service Location',
                icon: Icons.location_on,
                child: buildSelectionTile(
                  icon: Icons.map,
                  title: selectedLocation == null
                      ? 'Choose location on map'
                      : 'Selected location',
                  subtitle: selectedLocation?.address ??
                      'Tap to select where the professional should visit',
                  onTap: chooseLocation,
                ),
              ),

              // Service description.
              buildSection(
                title: 'Describe the Service',
                icon: Icons.description,
                child: TextField(
                  controller: descriptionController,
                  enabled: !isSubmitting,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    hintText: 'Explain the work you need done...',
                    filled: true,
                    fillColor: fundyGrey,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

              // Estimated price.
              buildSection(
                title: 'Estimated Price',
                icon: Icons.payments,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Estimated service price',
                      style: TextStyle(color: fundyBlack),
                    ),
                    Text(
                      'KSh ${widget.estimatedPrice.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: fundyRed,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              ),

              // Submit booking button.
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: isSubmitting ? null : submitBooking,
                  icon: isSubmitting
                      ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    isSubmitting
                        ? 'Submitting...'
                        : 'Book Professional',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fundyRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
