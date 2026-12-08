import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';

import '../../../data/repositories/property_repository.dart';
import '../../../domain/models/property.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../../core/config/app_config.dart';
import '../../../domain/services/recommendation_service.dart';
import '../../../core/widgets/login_gate_sheet.dart';

import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  int _index = 0;
  int? _maxPrice;
  String? _type;
  String? _facility;
  String _sort = 'rekomendasi';
  List<Property> _compare = [];
  final MapController _mapController = MapController();
  late Future<List<Property>> _listings;
  @override
  void initState() {
    super.initState();
    _listings = context.read<PropertyRepository>().search();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('onboarding_complete') != true && mounted)
        context.go('/onboarding');
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _refresh() => setState(
        () => _listings = context.read<PropertyRepository>().search(
              query: _search.text,
              maxPrice: _maxPrice,
              type: _type,
            ),
      );

  @override
  Widget build(BuildContext context) {
    final titles = ['Cari kos di Padang', 'Pencarian', 'Peta kos', 'Akun'];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tinggal Klik Mitra'),
        actions: [
          if (_compare.isNotEmpty)
            TextButton(
              onPressed: () => _showCompare(context),
              child: Text('Bandingkan ${_compare.length}'),
            ),
        ],
      ),
      body: SafeArea(
        child: _index == 3
            ? const SizedBox.shrink()
            : _index == 2
                ? _map()
                : RefreshIndicator(
                    onRefresh: () async => _refresh(),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(
                          titles[_index],
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Temukan tempat tinggal dekat kampus di Kota Padang.',
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _search,
                          onChanged: (_) => _refresh(),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: 'Nama kos, area, atau kampus',
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.tune),
                              onPressed: _filters,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          children: ['UNP', 'UNAND', 'UIN Imam Bonjol']
                              .map(
                                (name) => ActionChip(
                                  label: Text(name),
                                  onPressed: () {
                                    _search.text = name;
                                    _refresh();
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final type in [
                              null,
                              'putra',
                              'putri',
                              'campur'
                            ])
                              FilterChip(
                                label: Text(type ?? 'Semua tipe'),
                                selected: _type == type,
                                onSelected: (_) {
                                  setState(() => _type = type);
                                  _refresh();
                                },
                              ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final facility in [
                              null,
                              'AC',
                              'WiFi',
                              'KM dalam',
                              'Parkir',
                              'Dapur',
                            ])
                              FilterChip(
                                label: Text(facility ?? 'Semua fasilitas'),
                                selected: _facility == facility,
                                onSelected: (_) =>
                                    setState(() => _facility = facility),
                              ),
                          ],
                        ),
                        DropdownButtonFormField<String>(
                          value: _sort,
                          decoration:
                              const InputDecoration(labelText: 'Urutkan'),
                          items: const [
                            DropdownMenuItem(
                              value: 'rekomendasi',
                              child: Text('Rekomendasi'),
                            ),
                            DropdownMenuItem(
                              value: 'harga',
                              child: Text('Termurah'),
                            ),
                            DropdownMenuItem(
                              value: 'rating',
                              child: Text('Rating tertinggi'),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _sort = value ?? 'rekomendasi'),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _search.text.isEmpty
                              ? 'Kos pilihan di Padang'
                              : 'Hasil pencarian',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        FutureBuilder<List<Property>>(
                          future: _listings,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting)
                              return const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(32),
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            if (snapshot.hasError)
                              return _message(
                                'Kos gagal dimuat. Periksa koneksi lalu coba lagi.',
                                Icons.wifi_off,
                              );
                            var properties = [...?snapshot.data];
                            if (_facility != null)
                              properties.removeWhere(
                                (property) => !property.facilities.any(
                                  (item) =>
                                      item.toLowerCase() ==
                                      _facility!.toLowerCase(),
                                ),
                              );
                            if (_sort == 'harga')
                              properties.sort(
                                (a, b) =>
                                    a.monthlyPrice.compareTo(b.monthlyPrice),
                              );
                            else if (_sort == 'rating')
                              properties.sort(
                                (a, b) => b.rating.compareTo(a.rating),
                              );
                            else
                              properties = const RecommendationService().rank(
                                properties,
                                budget: _maxPrice ?? 1000000,
                                preferredFacilities: _facility == null
                                    ? const {'WiFi'}
                                    : {_facility!},
                              );
                            if (properties.isEmpty)
                              return _message(
                                'Belum ada kos yang cocok. Coba ubah kata pencarian atau filter.',
                                Icons.search_off,
                              );
                            return Column(
                              children: properties.map(_propertyCard).toList(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) {
          if (value == 3) {
            context.go('/akun');
            return;
          }
          setState(() => _index = value);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Beranda',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Cari'),
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Peta'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Akun',
          ),
        ],
      ),
    );
  }

  Widget _message(String text, IconData icon) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 42),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      );
  Widget _map() {
    if (AppConfig.googleMapsApiKey.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined, size: 54),
              const SizedBox(height: 12),
              const Text(
                'Tambahkan Google Maps API key untuk membuka peta interaktif.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => setState(() => _index = 1),
                child: const Text('Lihat daftar kos'),
              ),
            ],
          ),
        ),
      );
    }
    return FutureBuilder<List<Property>>(
      future: _listings,
      builder: (context, snapshot) {
        final properties = snapshot.data ?? [];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Expanded(child: Text('Kos di sekitar Padang')),
                  IconButton(
                    tooltip: 'Lokasi saya',
                    onPressed: _centerOnMe,
                    icon: const Icon(Icons.my_location),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FlutterMap(
                mapController: _mapController,
                options: const MapOptions(
                  initialCenter: LatLng(-0.9147, 100.4668),
                  initialZoom: 12,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'id.tinggalklik.tinggal_klik_mitra',
                  ),
                  MarkerLayer(
                    markers: [
                      for (final property in properties)
                        if (property.latitude.abs() > 0.0001 &&
                            property.longitude.abs() > 0.0001)
                          Marker(
                            point: LatLng(property.latitude, property.longitude),
                            width: 48,
                            height: 56,
                            child: Tooltip(
                              message:
                                  '${property.name} · Rp ${property.monthlyPrice}/bulan',
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                color: AppTheme.teal,
                                iconSize: 42,
                                onPressed: () => context.push(
                                  '/detail/${property.id}',
                                  extra: property,
                                ),
                                icon: const Icon(Icons.location_on),
                              ),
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
            ),
          ],
        );
      },
    );
  }

  Future<void> _centerOnMe() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied)
        permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Izin lokasi ditolak. Peta tetap menampilkan kos di Padang.',
              ),
            ),
          );
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      _mapController.move(LatLng(position.latitude, position.longitude), 14);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lokasi tidak tersedia saat ini.')),
        );
    }
  }

  Widget _propertyCard(Property property) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/detail/${property.id}', extra: property),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        property.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Favorit',
                      onPressed: () => _toggleFavorite(property),
                      icon: const Icon(Icons.favorite_border),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Bandingkan',
                      onSelected: (_) {
                        setState(() {
                          if (!_compare.contains(property) &&
                              _compare.length < 3)
                            _compare = [..._compare, property];
                        });
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'compare',
                          child: Text('Tambahkan ke perbandingan'),
                        ),
                      ],
                    ),
                  ],
                ),
                Text('${property.address}, ${property.district}'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: property.facilities
                      .take(4)
                      .map(
                        (f) => Chip(
                          label: Text(f),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
                Row(
                  children: [
                    const Icon(Icons.star, color: AppTheme.rating, size: 18),
                    Text(' ${property.rating.toStringAsFixed(1)}'),
                    const Spacer(),
                    Text(
                      _rupiah(property.monthlyPrice),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(' / bulan'),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  String _rupiah(int value) =>
      'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  void _gate(String label, {String? action}) {
    context.read<AuthProvider>().rememberAction(action ?? label);
    LoginGateSheet.show<void>(
      context,
      description: 'Masuk atau daftar untuk $label.',
      onLogin: () {
        Navigator.of(context).pop();
        context.go('/masuk');
      },
      onRegister: () {
        Navigator.of(context).pop();
        context.go('/daftar');
      },
      onLater: () => Navigator.of(context).pop(),
    );
  }

  Future<void> _toggleFavorite(Property property) async {
    if (!context.read<AuthProvider>().isAuthenticated) {
      _gate(
        'menyimpan ${property.name} sebagai favorit',
        action: 'favorite:${property.id}',
      );
      return;
    }
    try {
      await context.read<PropertyRepository>().toggleFavorite(property.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Favorit diperbarui.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Favorit gagal diperbarui: $error')),
        );
      }
    }
  }

  Future<void> _filters() async {
    final picked = await showModalBottomSheet<int?>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Harga maksimal per bulan')),
            for (final p in [null, 750000, 1000000, 1500000])
              ListTile(
                title: Text(p == null ? 'Semua harga' : 'Sampai ${_rupiah(p)}'),
                onTap: () => Navigator.pop(sheet, p),
              ),
          ],
        ),
      ),
    );
    setState(() => _maxPrice = picked);
    _refresh();
  }

  void _showCompare(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bandingkan kos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ..._compare.map(
                (p) => ListTile(
                  title: Text(p.name),
                  subtitle: Text(
                    '${p.type} | ${p.rating}/5 | ${_rupiah(p.monthlyPrice)}/bulan',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
