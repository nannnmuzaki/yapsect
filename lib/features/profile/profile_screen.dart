import 'package:flutter/material.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Profile"),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Avatar
          const Center(
            child: CircleAvatar(
              radius: 50,
              child: Text(
                "T",
                style: TextStyle(fontSize: 32),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Username
          const Center(
            child: Text(
              "tajrianbintang",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 4),

          // Email
          const Center(
            child: Text(
              "tajrianbintang@gmail.com",
              style: TextStyle(color: Colors.grey),
            ),
          ),

          const SizedBox(height: 24),
          const Divider(),

          // Info
          const ListTile(
            leading: Icon(Icons.info),
            title: Text("Status"),
            subtitle: Text("Using Yapsect (dummy profile)"),
          ),

          const ListTile(
            leading: Icon(Icons.lock),
            title: Text("Encryption"),
            subtitle: Text("End-to-end encrypted"),
          ),

          const Divider(),

          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              "Logout",
              style: TextStyle(color: Colors.red),
            ),
            onTap: () {
              // Dummy logout
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
