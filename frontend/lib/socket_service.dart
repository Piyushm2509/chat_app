import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'config.dart';

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  late IO.Socket socket;

  void connect(String username) {
    socket = IO.io(
      AppConfig.serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );
    socket.connect();
    socket.onConnect((_) {
      socket.emit('register', {'username': username});
    });
  }

  void disconnect() {
    socket.disconnect();
  }
}
