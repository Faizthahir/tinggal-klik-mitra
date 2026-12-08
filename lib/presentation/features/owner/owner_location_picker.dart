import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';

class OwnerLocationSelection {
  const OwnerLocationSelection({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final double latitude;
  final double longitude;
}

class OwnerLocationPickerDialog extends StatefulWidget {
  const OwnerLocationPickerDialog({
    super.key,
    this.initialAddress = '',
    this.initialLatitude,
    this.initialLongitude,
  });

  final String initialAddress;
  final double? initialLatitude;
  final double? initialLongitude;

  @override
  State<OwnerLocationPickerDialog> createState() =>
      _OwnerLocationPickerDialogState();
}

class _OwnerLocationPickerDialogState extends State<OwnerLocationPickerDialog> {
  static const _padang = LatLng(-0.9147, 100.4668);

  late final TextEditingController _search;
  final MapController _mapController = MapController();
  LatLng? _selectedPoint;
  String _selectedAddress = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
    final latitude = widget.initialLatitude;
    final longitude = widget.initialLongitude;
    if (latitude != null && longitude != null) {
      _selectedPoint = LatLng(latitude, longitude);
      _selectedAddress = widget.initialAddress;
      _search.text = widget.initialAddress;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _mapController.dispose();
    super.dispose();
  }

  LatLng get _cameraTarget => _selectedPoint ?? _padang;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 640,
        height: height > 760 ? 720 : height - 24,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pilih lokasi kos',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchAddress(),
                      decoration: InputDecoration(
                        hintText: 'Cari alamat atau nama tempat',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          tooltip: 'Cari alamat',
                          onPressed: _busy ? null : _searchAddress,
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Gunakan lokasi GPS saya',
                    onPressed: _busy ? null : _useCurrentLocation,
                    icon: const Icon(Icons.my_location),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _cameraTarget,
                      initialZoom: _selectedPoint == null ? 12 : 16,
                      onTap: (_, point) => _selectPoint(point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'id.tinggalklik.tinggal_klik_mitra',
                      ),
                      if (_selectedPoint != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _selectedPoint!,
                              width: 44,
                              height: 52,
                              child: const Icon(
                                Icons.location_on,
                                size: 42,
                                color: AppTheme.teal,
                              ),
                            ),
                          ],
                        ),
                      const RichAttributionWidget(
                        alignment: AttributionAlignment.bottomRight,
                        attributions: [
                          TextSourceAttribution('© OpenStreetMap contributors'),
                        ],
                      ),
                    ],
                  ),
                  if (_busy)
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Color(0x33000000),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on_outlined,
                          color: AppTheme.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedAddress.isEmpty
                              ? 'Pilih alamat, tekan tombol GPS, atau ketuk titik pada peta.'
                              : _selectedAddress,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _selectedAddress.isEmpty
                                ? AppTheme.textSecondary
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _selectedPoint == null || _busy
                        ? null
                        : () => Navigator.pop(
                              context,
                              OwnerLocationSelection(
                                address: _selectedAddress.isEmpty
                                    ? _search.text.trim()
                                    : _selectedAddress,
                                latitude: _selectedPoint!.latitude,
                                longitude: _selectedPoint!.longitude,
                              ),
                            ),
                    icon: const Icon(Icons.check),
                    label: const Text('Pakai lokasi ini'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _searchAddress() async {
    final query = _search.text.trim();
    if (query.isEmpty) {
      _showMessage('Ketik alamat atau nama tempat untuk mencari.');
      return;
    }
    setState(() => _busy = true);
    try {
      final matches = await locationFromAddress(query);
      if (matches.isEmpty) throw const FormatException('Alamat tidak ditemukan.');
      final location = matches.first;
      final point = LatLng(location.latitude, location.longitude);
      await _moveTo(point);
      await _resolvePoint(point, fallbackAddress: query);
    } catch (_) {
      _showMessage(
          'Alamat tidak ditemukan. Coba kata kunci lain atau pilih titik pada peta.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _busy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Aktifkan GPS perangkat, lalu coba lagi.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _showMessage('Izin lokasi ditolak. Izinkan akses lokasi untuk memakai GPS.');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _showMessage(
            'Izin lokasi diblokir. Aktifkan izin lokasi aplikasi melalui pengaturan.');
        await Geolocator.openAppSettings();
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final point = LatLng(position.latitude, position.longitude);
      await _moveTo(point);
      await _resolvePoint(point);
    } catch (_) {
      _showMessage('Lokasi GPS gagal diambil. Coba lagi atau pilih titik di peta.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectPoint(LatLng point) async {
    setState(() => _busy = true);
    try {
      await _resolvePoint(point);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolvePoint(
    LatLng point, {
    String fallbackAddress = '',
  }) async {
    if (mounted) {
      setState(() {
        _selectedPoint = point;
        _selectedAddress = fallbackAddress;
        _search.text = fallbackAddress;
      });
    }
    try {
      final placemarks =
          await placemarkFromCoordinates(point.latitude, point.longitude);
      if (placemarks.isNotEmpty && mounted) {
        final address = _formatAddress(placemarks.first);
        if (address.isNotEmpty) {
          setState(() {
            _selectedAddress = address;
            _search.text = address;
          });
        }
      }
    } catch (_) {
      // Titik tetap dapat dipakai walau layanan reverse geocoding gagal.
    }
  }

  String _formatAddress(Placemark place) {
    final parts = <String?>[
      place.street,
      place.subLocality,
      place.locality,
      place.subAdministrativeArea,
      place.administrativeArea,
      place.postalCode,
      place.country,
    ]
        .map((part) => part?.trim() ?? '')
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.fold<String>(
      '',
      (address, part) => address.toLowerCase().contains(part.toLowerCase())
          ? address
          : [address, part].where((value) => value.isNotEmpty).join(', '),
    );
  }

  Future<void> _moveTo(LatLng point) async {
    if (mounted) setState(() => _selectedPoint = point);
    _mapController.move(point, 16);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
