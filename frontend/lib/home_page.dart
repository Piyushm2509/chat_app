import 'package:flutter/material.dart';
import 'socket_service.dart';
import 'chat_page.dart';

class HomePage extends StatefulWidget {
  final String username;
  const HomePage({Key? key, required this.username}) : super(key: key);

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int onlineCount = 0;
  bool searching = false;

  @override
  void initState() {
    super.initState();
    final socket = SocketService().socket;

    socket.on('online_count', (data) {
      if (mounted) setState(() => onlineCount = data['count']);
    });

    socket.on('searching', (_) {
      if (mounted) setState(() => searching = true);
    });

    socket.on('search_cancelled', (_) {
      if (mounted) setState(() => searching = false);
    });

    socket.on('match_found', (data) {
      if (mounted) {
        setState(() => searching = false);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatPage(
              username: widget.username,
              partner: data['partner'],
              roomId: data['room_id'],
            ),
          ),
        );
      }
    });
  }

  void findMatch() {
    SocketService().socket.emit('find_match');
  }

  void cancelSearch() {
    SocketService().socket.emit('cancel_match');
    setState(() => searching = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A237E), Color(0xFF42A5F5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.white24,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.username,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.logout_rounded, color: Colors.white),
                      onPressed: () {
                        SocketService().disconnect();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Online users badge
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Colors.greenAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            '$onlineCount ${onlineCount == 1 ? 'user' : 'users'} online',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 60),

                    // Center icon
                    Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                      ),
                      child: searching
                          ? Padding(
                              padding: EdgeInsets.all(32),
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 3),
                            )
                          : Icon(Icons.people_alt_rounded,
                              size: 70, color: Colors.white),
                    ),

                    SizedBox(height: 32),

                    Text(
                      searching
                          ? 'Finding a match...'
                          : 'Connect with a random stranger',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    SizedBox(height: 40),

                    // Action button
                    SizedBox(
                      width: 220,
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: searching ? cancelSearch : findMatch,
                        icon: Icon(
                          searching ? Icons.close : Icons.shuffle_rounded,
                        ),
                        label: Text(
                          searching ? 'Cancel' : 'Start Connecting',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              searching ? Colors.red.shade400 : Colors.white,
                          foregroundColor: searching
                              ? Colors.white
                              : Color(0xFF1A237E),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
