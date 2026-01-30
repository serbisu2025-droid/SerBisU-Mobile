import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'size_config.dart';
import 'onboarding_contents.dart';
import '../../login/sign_in_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late PageController _controller;
  int _currentPage = 0;
  List colors = const [
    Colors.white,
    Colors.white,
    Colors.white,
  ];

  @override
  void initState() {
    _controller = PageController();
    _controller.addListener(() {
      setState(() {});
    });
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildDots({int? index}) {
    double page = 0;
    if (_controller.hasClients && _controller.position.hasContentDimensions) {
      page = _controller.page ?? 0;
    } else {
      page = _currentPage.toDouble();
    }

    double selectedness = (1.0 - (page - index!).abs()).clamp(0.0, 1.0);
    double width = 10 + (10 * selectedness);

    return Container(
      margin: const EdgeInsets.only(right: 5),
      height: 10,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        color: Color.lerp(
          const Color(0xFF003B73).withOpacity(0.2),
          const Color(0xFF003B73),
          selectedness,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    double width = SizeConfig.screenW!;

    return Scaffold(
      backgroundColor: colors[_currentPage],
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 3,
              child: PageView.builder(
                physics: const BouncingScrollPhysics(),
                controller: _controller,
                onPageChanged: (value) => setState(() => _currentPage = value),
                itemCount: contents.length,
                itemBuilder: (context, i) {
                  double scale = 1.0;
                  double opacity = 1.0;
                  double translate = 0.0;

                  if (_controller.position.hasContentDimensions) {
                    double page = _controller.page ?? 0;
                    double diff = page - i;

                    // Parallax and fade calculations
                    scale = (1 - (diff.abs() * 0.3)).clamp(0.8, 1.0);
                    opacity = (1 - (diff.abs() * 0.8)).clamp(0.0, 1.0);
                    translate = diff * width * 0.5; // Parallax speed
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Transform.translate(
                            offset: Offset(translate, 0),
                            child: Transform.scale(
                              scale: scale,
                              child: Opacity(
                                opacity: opacity,
                                child: Image.asset(
                                  contents[i].image,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(0, 20 * (1 - opacity)),
                            child: Column(
                              children: [
                                Text(
                                  contents[i].title,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: (width <= 550) ? 28 : 32,
                                    color: const Color(0xFF003B73),
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 15),
                                Text(
                                  contents[i].desc,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w400,
                                    fontSize: (width <= 550) ? 16 : 20,
                                    color: Colors.black54,
                                    height: 1.5,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Expanded(
              flex: 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      contents.length,
                      (int index) => _buildDots(index: index),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _currentPage + 1 == contents.length
                        ? Padding(
                            key: const ValueKey("start_btn"),
                            padding: const EdgeInsets.all(30),
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const SignInScreen()),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003B73),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                padding: (width <= 550)
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 100, vertical: 20)
                                    : EdgeInsets.symmetric(
                                        horizontal: width * 0.2, vertical: 25),
                                elevation: 5,
                                shadowColor:
                                    const Color(0xFF003B73).withOpacity(0.5),
                              ),
                              child: Text(
                                "GET STARTED",
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: (width <= 550) ? 14 : 16,
                                ),
                              ),
                            ),
                          )
                        : Padding(
                            key: const ValueKey("nav_btns"),
                            padding: const EdgeInsets.all(30),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    _controller.animateToPage(
                                      contents.length - 1,
                                      duration:
                                          const Duration(milliseconds: 400),
                                      curve: Curves.easeInOut,
                                    );
                                  },
                                  child: Text(
                                    "SKIP",
                                    style: GoogleFonts.poppins(
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.bold,
                                      fontSize: (width <= 550) ? 14 : 16,
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    _controller.nextPage(
                                      duration:
                                          const Duration(milliseconds: 400),
                                      curve: Curves.easeInOut,
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF003B73),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                    elevation: 2,
                                    padding: (width <= 550)
                                        ? const EdgeInsets.symmetric(
                                            horizontal: 30, vertical: 15)
                                        : const EdgeInsets.symmetric(
                                            horizontal: 40, vertical: 20),
                                  ),
                                  child: Text(
                                    "NEXT",
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: (width <= 550) ? 14 : 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
