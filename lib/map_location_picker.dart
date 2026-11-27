
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class MapLocation {
  final String address;
  final double latitude;
  final double longitude;

  const MapLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({super.key});

  @override
  State<MapLocationPicker> createState() =>
      _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  GoogleMapController? mapController;

  // Initial map position. This is only a starting view,
  // not the client's confirmed service location.
  static const LatLng initialPosition = LatLng(
    -1.286389,
    36.817223,
  );

  LatLng? selectedPosition;

  String selectedAddress = '';

  bool isLoadingAddress = false;
  bool isGettingLocation = false;

  String? errorMessage;

  @override
  void dispose() {
    mapController?.dispose();
    super.dispose();
  }

  Set<Marker> get markers {
    if (selectedPosition == null) {
      return {};
    }

    return {
      Marker(
        markerId: const MarkerId('service_location'),
        position: selectedPosition!,
        draggable: true,
        onDragEnd: (newPosition) {
          selectPoint(newPosition);
        },
        infoWindow: const InfoWindow(
          title: 'Service location',
          snippet: 'Selected service location',
        ),
      ),
    };
  }

  Future<void> selectPoint(LatLng position) async {
    setState(() {
      selectedPosition = position;
      selectedAddress = '';
      isLoadingAddress = true;
      errorMessage = null;
    });

    await getAddressFromCoordinates(position);
  }

  Future<void> getAddressFromCoordinates(
      LatLng position,
      ) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (!mounted ||
          selectedPosition?.latitude != position.latitude ||
          selectedPosition?.longitude != position.longitude) {
        return;
      }

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;

        final addressParts = <String>[
          if ((place.name ?? '').trim().isNotEmpty)
            place.name!.trim(),
          if ((place.subLocality ?? '').trim().isNotEmpty)
            place.subLocality!.trim(),
          if ((place.locality ?? '').trim().isNotEmpty)
            place.locality!.trim(),
          if ((place.administrativeArea ?? '').trim().isNotEmpty)
            place.administrativeArea!.trim(),
          if ((place.country ?? '').trim().isNotEmpty)
            place.country!.trim(),
        ];

        // Remove duplicate address components.
        final uniqueParts = addressParts.toSet().toList();

        setState(() {
          selectedAddress = uniqueParts.isNotEmpty
              ? uniqueParts.join(', ')
              : coordinateAddress(position);
          isLoadingAddress = false;
        });
      } else {
        setState(() {
          selectedAddress = coordinateAddress(position);
          isLoadingAddress = false;
        });
      }
    } catch (e) {
      if (!mounted ||
          selectedPosition?.latitude != position.latitude ||
          selectedPosition?.longitude != position.longitude) {
        return;
      }

      // Allow the client to continue using coordinates
      // even if address lookup is unavailable.
      setState(() {
        selectedAddress = coordinateAddress(position);
        isLoadingAddress = false;
      });
    }
  }

  String coordinateAddress(LatLng position) {
    return 'Selected location '
        '(${position.latitude.toStringAsFixed(6)}, '
        '${position.longitude.toStringAsFixed(6)})';
  }

  Future<void> getCurrentLocation() async {
    if (isGettingLocation) return;

    setState(() {
      isGettingLocation = true;
      errorMessage = null;
    });

    try {
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception(
          'Please enable your phone location services.',
        );
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception(
          'Location permission was denied.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is permanently denied. '
              'Please enable it in your phone settings.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      final point = LatLng(
        position.latitude,
        position.longitude,
      );

      await mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: point,
            zoom: 17,
          ),
        ),
      );

      await selectPoint(point);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e
            .toString()
            .replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isGettingLocation = false;
        });
      }
    }
  }

  void confirmLocation() {
    if (selectedPosition == null) {
      showMessage('Please select a location on the map.');
      return;
    }

    if (isLoadingAddress) {
      showMessage('Please wait while the address is being identified.');
      return;
    }

    final result = MapLocation(
      address: selectedAddress.isNotEmpty
          ? selectedAddress
          : coordinateAddress(selectedPosition!),
      latitude: selectedPosition!.latitude,
      longitude: selectedPosition!.longitude,
    );

    Navigator.pop(context, result);
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFC90012),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFE53935),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Select Service Location',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: initialPosition,
              zoom: 12,
            ),
            onMapCreated: (controller) {
              mapController = controller;
            },
            onTap: selectPoint,
            markers: markers,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: true,
          ),

          // Instructions at the top of the map.
          Positioned(
            top: 15,
            left: 15,
            right: 15,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.location_searching,
                    color: Color(0xFFE53935),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tap the map to select exactly where '
                          'you need the service.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Current location button.
          Positioned(
            right: 15,
            bottom: 205,
            child: FloatingActionButton(
              heroTag: 'current_location_button',
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFFE53935),
              onPressed:
              isGettingLocation ? null : getCurrentLocation,
              child: isGettingLocation
                  ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFE53935),
                ),
              )
                  : const Icon(Icons.my_location),
            ),
          ),

          // Bottom location confirmation panel.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                18,
                18,
                18,
                25,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your selected location',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF171717),
                      ),
                    ),

                    const SizedBox(height: 10),

                    if (isLoadingAddress)
                      const Row(
                        children: [
                          SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFFE53935),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Identifying your address...',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (selectedPosition == null)
                      const Text(
                        'No location selected yet. Tap the map '
                            'or use the current location button.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      )
                    else
                      Row(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Color(0xFFE53935),
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedAddress,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),

                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    if (selectedPosition != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Lat: ${selectedPosition!.latitude.toStringAsFixed(6)}  '
                            'Lng: ${selectedPosition!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],

                    const SizedBox(height: 17),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed:
                        selectedPosition == null ||
                            isLoadingAddress
                            ? null
                            : confirmLocation,
                        icon: const Icon(Icons.check_circle),
                        label: const Text(
                          'Confirm Service Location',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                          const Color(0xFFE53935),
                          disabledBackgroundColor: Colors.grey,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
