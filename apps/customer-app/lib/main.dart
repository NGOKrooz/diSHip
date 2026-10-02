import 'package:flutter/material.dart';

import 'features/auth/screens/auth_screen.dart';
import 'features/cart/screens/cart_screen.dart';
import 'features/checkout/screens/checkout_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/menu/screens/menu_screen.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'features/order_tracking/screens/order_tracking_screen.dart';
import 'features/profile/screens/profile_screen.dart';
import 'features/vendor_details/screens/vendor_details_screen.dart';
import 'features/vendors/screens/vendors_screen.dart';

void main() {
  runApp(const GooChopCustomerApp());
}

class GooChopCustomerApp extends StatelessWidget {
  const GooChopCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "gooChop",
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFC2542D), // terracotta - draft, not final
        scaffoldBackgroundColor: const Color(0xFFFBF6EF),
      ),
      initialRoute: '/onboarding',
      routes: {
        '/onboarding': (_) => const OnboardingScreen(),
        '/auth': (_) => const AuthScreen(),
        '/home': (_) => const HomeScreen(),
        '/vendors': (_) => const VendorsScreen(),
        '/vendor-details': (_) => const VendorDetailsScreen(),
        '/menu': (_) => const MenuScreen(),
        '/cart': (_) => const CartScreen(),
        '/checkout': (_) => const CheckoutScreen(),
        '/order-tracking': (_) => const OrderTrackingScreen(),
        '/profile': (_) => const ProfileScreen(),
      },
    );
  }
}
