import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_provider.dart';

class ManagerHomeScreen extends StatefulWidget {
  const ManagerHomeScreen({Key? key}) : super(key: key);

  @override
  State<ManagerHomeScreen> createState() => _ManagerHomeScreenState();
}

class _ManagerHomeScreenState extends State<ManagerHomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Menejer - Bosh Menyu'),
        actions: [
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                child: const Text('Profil'),
                onTap: () {
                  Navigator.pushNamed(context, '/profile');
                },
              ),
              PopupMenuItem(
                child: const Text('Chiqish'),
                onTap: () async {
                  await context.read<AuthProvider>().logout();
                  if (mounted) {
                    Navigator.of(context).pushReplacementNamed('/login');
                  }
                },
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          children: [
            _buildMenuCard(
              context,
              'Foydalanuvchilar',
              Icons.people,
              () {
                Navigator.pushNamed(context, '/users');
              },
            ),
            _buildMenuCard(
              context,
              'Smena',
              Icons.schedule,
              () {
                Navigator.pushNamed(context, '/shift');
              },
            ),
            _buildMenuCard(
              context,
              'Restoran',
              Icons.restaurant,
              () {
                Navigator.pushNamed(context, '/restaurant');
              },
            ),
            _buildMenuCard(
              context,
              'Stolllar',
              Icons.table_restaurant,
              () {
                Navigator.pushNamed(context, '/tables');
              },
            ),
            _buildMenuCard(
              context,
              'Menyu',
              Icons.menu_book,
              () {
                Navigator.pushNamed(context, '/menu');
              },
            ),
            _buildMenuCard(
              context,
              'Zakazlar',
              Icons.assignment,
              () {
                Navigator.pushNamed(context, '/orders');
              },
            ),
            _buildMenuCard(
              context,
              'Statistika',
              Icons.bar_chart,
              () {
                Navigator.pushNamed(context, '/stats');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 48,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
