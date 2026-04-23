import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'login_page.dart';

class CounterPage extends StatefulWidget {
  final String username;
  const CounterPage({Key? key, required this.username}) : super(key: key);

  @override
  _CounterPageState createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  final String baseUrl = "http://10.0.2.2:3000";

  int counter = 0;
  bool isLoading = false;

  Future<void> getCounter() async {
    final response = await http.get(
        Uri.parse('$baseUrl/counter?username=${widget.username}'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      setState(() => counter = data['value']);
    }
  }

  Future<void> incrementCounter() async {
    setState(() => isLoading = true);
    final response = await http.post(
      Uri.parse('$baseUrl/increment'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"username": widget.username}),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      setState(() => counter = data['value']);
    }
    setState(() => isLoading = false);
  }

  Future<void> decrementCounter() async {
    setState(() => isLoading = true);
    final response = await http.post(
      Uri.parse('$baseUrl/decrement'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"username": widget.username}),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      setState(() => counter = data['value']);
    }
    setState(() => isLoading = false);
  }

  void logout() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Logout", style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to logout?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => LoginPage()),
              );
            },
            child: Text("Logout"),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    getCounter();
  }

  Color get counterColor {
    if (counter > 0) return Color(0xFF1B5E20);
    if (counter < 0) return Colors.red.shade700;
    return Color(0xFF1A237E);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Color(0xFF1A237E),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white24,
              radius: 16,
              child: Icon(Icons.person, color: Colors.white, size: 18),
            ),
            SizedBox(width: 10),
            Text(
              "Hi, ${widget.username}",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: logout,
            icon: Icon(Icons.logout_rounded),
            tooltip: "Logout",
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Counter card
            Container(
              width: 260,
              padding: EdgeInsets.symmetric(vertical: 40, horizontal: 32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    "Counter",
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 16),
                  AnimatedDefaultTextStyle(
                    duration: Duration(milliseconds: 200),
                    style: TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.bold,
                      color: counterColor,
                    ),
                    child: Text("$counter"),
                  ),
                ],
              ),
            ),

            SizedBox(height: 48),

            // Buttons row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Decrement
                _ActionButton(
                  icon: Icons.remove_rounded,
                  color: Colors.red.shade600,
                  onPressed: isLoading ? null : decrementCounter,
                ),
                SizedBox(width: 24),

                // Reset
                _ActionButton(
                  icon: Icons.refresh_rounded,
                  color: Colors.grey.shade600,
                  onPressed: isLoading ? null : getCounter,
                  size: 48,
                ),
                SizedBox(width: 24),

                // Increment
                _ActionButton(
                  icon: Icons.add_rounded,
                  color: Color(0xFF1B5E20),
                  onPressed: isLoading ? null : incrementCounter,
                ),
              ],
            ),

            SizedBox(height: 32),

            if (isLoading)
              CircularProgressIndicator(
                color: Color(0xFF1A237E),
                strokeWidth: 2.5,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final double size;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.size = 60,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(size / 3)),
          padding: EdgeInsets.zero,
          elevation: 4,
        ),
        child: Icon(icon, size: size * 0.5),
      ),
    );
  }
}