import 'package:app/app_colors.dart';
import 'package:flutter/material.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  final List<_OnboardPageData> _pages = const [
    _OnboardPageData(
      title: 'Discover Ready-\nMade Plans',
      subtitle:
          'Browse curated hangout plans with multiple activities in one flow — dinner, cinema, dessert, and more. No searching, no stress.',
      icon: Icons.movie_filter_outlined,
    ),
    _OnboardPageData(
      title: 'Plan Together\nchoose INN or OUT ?',
      subtitle:
          'Invite your friends and get instant IN/OUT responses. Everyone stays aligned without endless messaging or confusion.',
      icon: Icons.thumb_up_alt_outlined,
    ),
    _OnboardPageData(
      title: 'Register & Split\nPayments Easily',
      subtitle:
          'Register for the entire plan in one tap and let the app split the bill automatically. Smooth booking, transparent payments.',
      icon: Icons.payments_outlined,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    final isLast = _index == _pages.length - 1;
    if (isLast) {
      widget.onFinished();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'INN',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: innGreen,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final page = _pages[i];
                    return Column(
                      children: [
                        const SizedBox(height: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: _PlaceholderImage(
                              icon: page.icon,
                              tint: innGreen,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        _Dots(count: _pages.length, index: _index),
                        const SizedBox(height: 26),
                        Text(
                          page.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            page.subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.35,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: innGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Text(
                    _index == _pages.length - 1 ? 'Start' : 'Next',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardPageData {
  final String title;
  final String subtitle;
  final IconData icon;

  const _OnboardPageData({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class _Dots extends StatelessWidget {
  final int count;
  final int index;

  const _Dots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final selected = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: selected ? 18 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: selected ? innGreen : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}

class _PlaceholderImage extends StatelessWidget {
  final IconData icon;
  final Color tint;

  const _PlaceholderImage({required this.icon, required this.tint});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 30),
          decoration: BoxDecoration(
            color: tint.withOpacity(0.08),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: tint.withOpacity(0.18)),
          ),
          child: Stack(
            children: [
              Positioned(
                right: 18,
                top: 18,
                child: _SmallBubble(icon: Icons.chat_bubble_outline, tint: tint),
              ),
              Positioned(
                left: 18,
                top: 38,
                child: _SmallBubble(icon: Icons.favorite_border, tint: tint),
              ),
              Center(
                child: Icon(icon, size: 92, color: tint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallBubble extends StatelessWidget {
  final IconData icon;
  final Color tint;

  const _SmallBubble({required this.icon, required this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset: const Offset(0, 8),
            color: Colors.black.withOpacity(0.08),
          ),
        ],
      ),
      child: Icon(icon, color: tint),
    );
  }
}

