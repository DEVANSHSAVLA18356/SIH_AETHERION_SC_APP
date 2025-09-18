import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  @override
  _OnboardingScreenState createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  PageController _pageController = PageController();
  int _currentPage = 0;

  List<Map<String, String>> onboardingData = [
    {
      "animation": "animations/animation1.json",
      "title": "Welcome to the PATH App",
      "subtitle": "Experience a seamless login and attendance system.",
    },
    {
      "animation": "animations/animation2.json",
      "title": "Smart & Secure",
      "subtitle": "Keep your data safe with advanced security.",
    },
    {
      "animation": "animations/animation3.json",
      "title": "Get Started",
      "subtitle": "Sign in and explore amazing features.",
    },
  ];

  void nextPage() {
    if (_currentPage < onboardingData.length - 1) {
      _pageController.nextPage(duration: Duration(milliseconds: 500), curve: Curves.ease);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFFFF), // Dutch White background
      body: Stack(
        children: [
          // Background Design
          Positioned(
            top: -100,
            left: -150,
            child: AnimatedContainer(
              duration: Duration(seconds: 2),
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x88BFEDFF).withOpacity(0.5), // Wine with opacity
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            right: -200,
            child: AnimatedContainer(
              duration: Duration(seconds: 2),
              width: 450,
              height: 450,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFFCCEA).withOpacity(0.6), // Darker Wine
              ),
            ),
          ),

          // Onboarding Content
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // PageView
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemCount: onboardingData.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Lottie Animation
                          Lottie.asset(
                            onboardingData[index]["animation"]!,
                            width: 300,
                            height: 300,
                            fit: BoxFit.cover,
                          ),
                          SizedBox(height: 20),

                          // Title
                          Text(
                            onboardingData[index]["title"]!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFF000000)),
                          ),
                          SizedBox(height: 10),

                          // Subtitle
                          Text(
                            onboardingData[index]["subtitle"]!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: Color(0xFF000000)), // Muted Wine
                          ),
                          SizedBox(height: 30),

                          // Dots Indicator
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              onboardingData.length,
                                  (dotIndex) => Container(
                                margin: EdgeInsets.symmetric(horizontal: 5),
                                width: _currentPage == dotIndex ? 12 : 8,
                                height: _currentPage == dotIndex ? 12 : 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _currentPage == dotIndex ? Color(0xFF000000) : Color(0xFFB97C7C), // Muted Wine
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Bottom Navigation
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: nextPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF000000), // Wine
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: Text(
                      _currentPage == onboardingData.length - 1 ? "Get Started" : "Next",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
