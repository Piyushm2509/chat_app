import 'package:flutter/material.dart';
import 'socket_service.dart';

class ChatMessage {
  final String sender;
  final String content;
  final bool isMe;
  ChatMessage({required this.sender, required this.content, required this.isMe});
}

class ChatPage extends StatefulWidget {
  final String username;
  final String partner;
  final String roomId;

  const ChatPage({
    Key? key,
    required this.username,
    required this.partner,
    required this.roomId,
  }) : super(key: key);

  @override
  _ChatPageState createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final List<ChatMessage> messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool partnerLeft = false;

  @override
  void initState() {
    super.initState();
    final socket = SocketService().socket;

    socket.on('receive_message', (data) {
      if (mounted) {
        setState(() {
          messages.add(ChatMessage(
            sender: data['sender'],
            content: data['content'],
            isMe: data['sender'] == widget.username,
          ));
        });
        _scrollToBottom();
      }
    });

    socket.on('partner_left', (_) {
      if (mounted) setState(() => partnerLeft = true);
    });
  }

  @override
  void dispose() {
    socket_cleanup();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void socket_cleanup() {
    final socket = SocketService().socket;
    socket.off('receive_message');
    socket.off('partner_left');
  }

  void sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty || partnerLeft) return;
    SocketService().socket.emit('send_message', {
      'room_id': widget.roomId,
      'content': text,
    });
    _controller.clear();
  }

  void endChat() {
    SocketService().socket.emit('end_chat', {'room_id': widget.roomId});
    Navigator.pop(context);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF0F4FF),
      appBar: AppBar(
        backgroundColor: Color(0xFF1A237E),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white24,
              radius: 16,
              child: Text(
                widget.partner[0].toUpperCase(),
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.partner,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  partnerLeft ? 'Left the chat' : 'Connected',
                  style: TextStyle(
                      fontSize: 12,
                      color:
                          partnerLeft ? Colors.red.shade200 : Colors.greenAccent),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: endChat,
            icon: Icon(Icons.close, color: Colors.white),
            label:
                Text('End', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
      body: Column(
        children: [
          // Partner left banner
          if (partnerLeft)
            Container(
              width: double.infinity,
              color: Colors.red.shade100,
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '${widget.partner} has left the chat.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.red.shade800, fontWeight: FontWeight.w600),
              ),
            ),

          // Messages
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble_outline,
                            size: 60, color: Colors.blue.shade200),
                        SizedBox(height: 12),
                        Text(
                          'Say hi to ${widget.partner}!',
                          style: TextStyle(
                              color: Colors.blueGrey, fontSize: 16),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                    itemCount: messages.length,
                    itemBuilder: (_, i) => _buildBubble(messages[i]),
                  ),
          ),

          // Input bar
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    enabled: !partnerLeft,
                    onSubmitted: (_) => sendMessage(),
                    decoration: InputDecoration(
                      hintText: partnerLeft
                          ? 'Chat ended'
                          : 'Type a message...',
                      filled: true,
                      fillColor: Color(0xFFF0F4FF),
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor:
                      partnerLeft ? Colors.grey : Color(0xFF1A237E),
                  child: IconButton(
                    icon: Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    onPressed: partnerLeft ? null : sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(ChatMessage msg) {
    final isMe = msg.isMe;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: Color(0xFF1A237E),
              child: Text(
                msg.sender[0].toUpperCase(),
                style:
                    TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
            SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? Color(0xFF1A237E) : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2))
                ],
              ),
              child: Text(
                msg.content,
                style: TextStyle(
                  color: isMe ? Colors.white : Colors.black87,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          if (isMe) SizedBox(width: 6),
        ],
      ),
    );
  }
}
