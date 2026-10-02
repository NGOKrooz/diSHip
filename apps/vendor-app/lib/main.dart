import 'package:flutter/material.dart';

import 'features/auth/screens/auth_screen.dart';
import 'features/dashboard/screens/dashboard_screen.dart';
import 'features/incoming_orders/screens/incoming_orders_screen.dart';
import 'features/menu_management/screens/menu_management_screen.dart';

void main() {
  runApp(const GooChopVendorApp());
}

class GooChopVendorApp extends StatelessWidget {
  const GooChopVendorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "gooChop Vendor",
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFC2542D), // terracotta - draft, not final
        scaffoldBackgroundColor: const Color(0xFFFBF6EF),
      ),
      initialRoute: '/auth',
      routes: {
        '/auth': (_) => const AuthScreen(),
        '/dashboard': (_) => const DashboardScreen(),
        '/menu-management': (_) => const MenuManagementScreen(),
        '/incoming-orders': (_) => const IncomingOrdersScreen(),
      },
    );
  }
}
