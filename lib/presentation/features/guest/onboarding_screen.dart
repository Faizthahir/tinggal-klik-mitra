import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;
  static const _slides = [
    (
      Icons.search,
      'Temukan kos yang cocok',
      'Cari kos di sekitar UNP, UNAND, dan UIN Imam Bonjol.',
    ),
    (
      Icons.map_outlined,
      'Lihat lokasi dan fasilitas',
      'Bandingkan harga, fasilitas, dan jarak sebelum memilih.',
    ),
    (
      Icons.home_work_outlined,
      'Kelola sewa lebih mudah',
      'Booking, tagihan, dan komunikasi dengan pemilik dalam satu aplikasi.',
    ),
  ];
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _page,
              onPageChanged: (value) => setState(() => _index = value),
              children: _slides
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            s.$1,
                            size: 90,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 28),
                          Text(
                            s.$2,
                            style: Theme.of(context).textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.$3,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _slides.length,
              (i) => Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == _index
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                TextButton(onPressed: _finish, child: const Text('Lewati')),
                const Spacer(),
                FilledButton(
                  onPressed: () => _index == _slides.length - 1
                      ? _finish()
                      : _page.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                  child: Text(
                    _index == _slides.length - 1 ? 'Mulai' : 'Lanjut',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
