import 'package:flutter/material.dart';

import 'features/active_delivery/screens/active_delivery_screen.dart';
import 'features/auth/screens/auth_screen.dart';
import 'features/available_deliveries/screens/available_deliveries_screen.dart';
import 'features/map_view/screens/map_view_screen.dart';

void main() {
  runApp(const GooChopRiderApp());
}

class GooChopRiderApp extends StatelessWidget {
  const GooChopRiderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "gooChop Rider",
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFC2542D), // terracotta - draft, not final
        scaffoldBackgroundColor: const Color(0xFFFBF6EF),
      ),
      initialRoute: '/auth',
      routes: {
        '/auth': (_) => const AuthScreen(),
        '/available-deliveries': (_) => const AvailableDeliveriesScreen(),
        '/active-delivery': (_) => const ActiveDeliveryScreen(),
        '/map-view': (_) => const MapViewScreen(),
      },
    );
  }
}
