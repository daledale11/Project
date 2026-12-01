import 'dart:async';

import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.nextScreenBuilder});

  final WidgetBuilder nextScreenBuilder;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(builder: widget.nextScreenBuilder),
      );
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF9FCFF), Color(0xFFEAF4FF), Colors.white],
              ),
            ),
          ),
          const _BackgroundDecoration(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final logoSize = (constraints.maxHeight * 0.22).clamp(
                  84.0,
                  136.0,
                );

                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 84),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.82, end: 1),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutBack,
                          builder: (context, scale, child) {
                            return Opacity(
                              opacity: scale.clamp(0.0, 1.0),
                              child: Transform.scale(
                                scale: scale,
                                child: child,
                              ),
                            );
                          },
                          child: _TeamworkLogo(size: logoSize),
                        ),
                        const SizedBox(height: 30),
                        const Text(
                          'Group Task Manager',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF17365D),
                            fontSize: 30,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Organize Together, Achieve Together.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF62758D),
                            fontSize: 15,
                            height: 1.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              minimum: EdgeInsets.only(bottom: 24),
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2878E5)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamworkLogo extends StatelessWidget {
  const _TeamworkLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.29),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4A9AF5), Color(0xFF1766D1)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2878E5).withValues(alpha: 0.25),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Icon(
              Icons.groups_rounded,
              size: size * 0.59,
              color: Colors.white,
            ),
          ),
          Positioned(
            right: -7,
            bottom: -7,
            child: Container(
              width: size * 0.37,
              height: size * 0.37,
              decoration: BoxDecoration(
                color: const Color(0xFF43C99A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: size * 0.22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackgroundDecoration extends StatelessWidget {
  const _BackgroundDecoration();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          const Positioned(
            top: -76,
            right: -54,
            child: _SoftCircle(size: 220, color: Color(0x182878E5)),
          ),
          const Positioned(
            left: -82,
            bottom: 60,
            child: _SoftCircle(size: 190, color: Color(0x124A9AF5)),
          ),
          Positioned(
            top: MediaQuery.sizeOf(context).height * 0.27,
            right: 42,
            child: const _SoftCircle(size: 14, color: Color(0x332878E5)),
          ),
          Positioned(
            left: 52,
            bottom: MediaQuery.sizeOf(context).height * 0.28,
            child: const _SoftCircle(size: 9, color: Color(0x334A9AF5)),
          ),
        ],
      ),
    );
  }
}

class _SoftCircle extends StatelessWidget {
  const _SoftCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
