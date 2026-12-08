import 'package:flutter/material.dart';

import '../owner/owner_tools_screen.dart';
import '../admin/admin_dashboard.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key, required this.role});
  final String role;
  @override
  Widget build(BuildContext context) =>
      role == 'owner' ? const OwnerToolsScreen() : const AdminDashboard();
}
