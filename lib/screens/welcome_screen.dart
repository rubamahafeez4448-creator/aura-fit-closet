import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../style/app_style.dart';
import 'login_screen.dart';

/// Welcome / Onboarding screen.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      body: SafeArea(
        child: Column(
          children: [
            // ─── Top illustration area ─────────────────────────────────────
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                decoration: BoxDecoration(
                  color: AppStyle.lightPink,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Decorative circles
                    Positioned(
                      top: -20,
                      right: -20,
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: AppStyle.dustyPink.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: -15,
                      child: Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: AppStyle.sageGreen.withValues(alpha: 0.4),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    // Central illustration
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            color: AppStyle.dustyPink,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color:
                                    AppStyle.dustyPink.withValues(alpha: 0.4),
                                blurRadius: 30,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.checkroom,
                            size: 64,
                            color: AppStyle.onGold,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Feature pills
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _featurePill('Wardrobe'),
                            _featurePill('Outfit Planner'),
                            _featurePill('Weather Tips'),
                            _featurePill('Mix & Match'),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // ─── Text & Actions ───────────────────────────────────────────
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 32),
                    Text(
                      'Your Style,\nYour Closet.',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: AppStyle.darkBrown,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Organise your wardrobe, discover outfit combinations, '
                      'check weather-based suggestions, and plan what to wear tomorrow.',
                      style: GoogleFonts.lato(
                        fontSize: 14,
                        color: AppStyle.mutedGrey,
                        height: 1.6,
                      ),
                    ),
                    const Spacer(),
                    // Get Started button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: AppStyle.primaryButton,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(initialTab: 1),
                          ),
                        ),
                        child: const Text('Get Started'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Login option
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: AppStyle.outlineButton,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(initialTab: 0),
                          ),
                        ),
                        child: const Text('I Already Have an Account'),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _featurePill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Text(
        label,
        style: GoogleFonts.lato(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppStyle.darkBrown,
        ),
      ),
    );
  }
}
