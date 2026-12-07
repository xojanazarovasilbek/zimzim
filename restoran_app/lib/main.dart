import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/auth_provider.dart';
import 'screens/login_screen.dart';
import 'screens/waiter_home_screen.dart';
import 'screens/cashier_home_screen.dart';
import 'screens/manager_home_screen.dart';
import 'screens/table_detail_screen.dart';
import 'screens/payment_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/manager_screens.dart';
import 'screens/shift_screen.dart';
import 'screens/kitchen_home_screen.dart';
import 'screens/owner_home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RestoranliqApp());
}

class RestoranliqApp extends StatelessWidget {
  const RestoranliqApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AuthProvider(),
      child: MaterialApp(
        title: 'Restoran Boshqarish',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true,
        ),
        home: const SplashScreen(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/profile': (context) => const ProfileScreen(),
          '/users': (context) => const UsersScreen(),
          '/shift': (context) => const ShiftScreen(),
          '/restaurant': (context) => const FloorsScreen(),
          '/tables': (context) => const TablesAdminScreen(),
          '/menu': (context) => const MenuAdminScreen(),
          '/orders': (context) => const OrdersAdminScreen(),
          '/stats': (context) => const StatsScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/home') {
            return MaterialPageRoute(
              builder: (context) {
                final userRole = context.read<AuthProvider>().user?.role;
                if (userRole == 'waiter') {
                  return const WaiterHomeScreen();
                } else if (userRole == 'cashier') {
                  return const CashierHomeScreen();
                } else if (userRole == 'manager') {
                  return const ManagerHomeScreen();
                } else if (userRole == 'kitchen') {
                  return const KitchenHomeScreen();
                } else if (userRole == 'owner') {
                  return const OwnerHomeScreen();
                }
                return const LoginScreen();
              },
            );
          } else if (settings.name == '/table_detail') {
            final tableId = settings.arguments as int;
            return MaterialPageRoute(
              builder: (context) => TableDetailScreen(tableId: tableId),
            );
          } else if (settings.name == '/payment') {
            final orderId = settings.arguments as int;
            return MaterialPageRoute(
              builder: (context) => PaymentScreen(orderId: orderId),
            );
          }
          return null;
        },
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      final authProvider = context.read<AuthProvider>();
      final isAuthenticated = await authProvider.initializeAuth();
      if (mounted) {
        if (isAuthenticated) {
          Navigator.of(context).pushReplacementNamed('/home');
        } else {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant,
              size: 80,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 24),
            const Text(
              'Restoran Boshqarish',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
