from flask import Flask, jsonify, request
from flask_cors import CORS
from flask_socketio import SocketIO, emit, join_room, leave_room
import sqlite3
import uuid
import os
import eventlet
eventlet.monkey_patch()

app = Flask(__name__)
app.config['SECRET_KEY'] = os.environ.get('SECRET_KEY', 'chatapp_secret')
CORS(app, resources={r"/*": {"origins": "*"}})
socketio = SocketIO(app, cors_allowed_origins="*", async_mode='eventlet')

# In-memory state
waiting_queue = []   # [{'sid': ..., 'username': ...}]
active_rooms  = {}   # room_id -> {'users': [u1, u2], 'sids': [s1, s2]}
sid_info      = {}   # sid -> {'username': ..., 'room_id': ...}

# ---------- DATABASE ----------
def get_db():
    conn = sqlite3.connect('app.db')
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    conn = get_db()
    c = conn.cursor()
    c.execute('''CREATE TABLE IF NOT EXISTS users (
        id       INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE,
        password TEXT
    )''')
    c.execute('''CREATE TABLE IF NOT EXISTS messages (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        room_id   TEXT,
        sender    TEXT,
        content   TEXT,
        timestamp DATETIME DEFAULT CURRENT_TIMESTAMP
    )''')
    c.execute("INSERT OR IGNORE INTO users (username, password) VALUES ('admin', '1234')")
    conn.commit()
    conn.close()

init_db()

# ---------- REST: LOGIN ----------
@app.route('/login', methods=['POST'])
def login():
    data = request.json
    conn = get_db(); c = conn.cursor()
    c.execute("SELECT * FROM users WHERE username=? AND password=?",
              (data['username'], data['password']))
    user = c.fetchone()
    conn.close()
    if user:
        return jsonify({"success": True,  "message": "Login successful"})
    return jsonify({"success": False, "message": "Invalid username or password"}), 401

# ---------- REST: SIGNUP ----------
@app.route('/signup', methods=['POST'])
def signup():
    data    = request.json
    username = data.get('username', '').strip()
    password = data.get('password', '').strip()
    if not username or not password:
        return jsonify({"success": False, "message": "Fields required"}), 400
    conn = get_db(); c = conn.cursor()
    c.execute("SELECT id FROM users WHERE username=?", (username,))
    if c.fetchone():
        conn.close()
        return jsonify({"success": False, "message": "Username already taken"}), 409
    c.execute("INSERT INTO users (username, password) VALUES (?, ?)", (username, password))
    conn.commit(); conn.close()
    return jsonify({"success": True, "message": "Account created successfully"})

# ---------- SOCKET: connect ----------
@socketio.on('connect')
def on_connect():
    pass

# ---------- SOCKET: register ----------
@socketio.on('register')
def on_register(data):
    sid      = request.sid
    username = data.get('username', '')
    sid_info[sid] = {'username': username, 'room_id': None}
    socketio.emit('online_count', {'count': len(sid_info)})

# ---------- SOCKET: disconnect ----------
@socketio.on('disconnect')
def on_disconnect():
    sid = request.sid
    if sid not in sid_info:
        return
    info = sid_info.pop(sid)

    # Remove from queue
    global waiting_queue
    waiting_queue = [u for u in waiting_queue if u['sid'] != sid]

    # Notify chat partner
    room_id = info.get('room_id')
    if room_id and room_id in active_rooms:
        emit('partner_left', room=room_id, include_self=False)
        del active_rooms[room_id]

    socketio.emit('online_count', {'count': len(sid_info)})

# ---------- SOCKET: find_match ----------
@socketio.on('find_match')
def on_find_match():
    sid      = request.sid
    username = sid_info.get(sid, {}).get('username', '')

    # Avoid duplicate queue entry
    if any(u['sid'] == sid for u in waiting_queue):
        return

    # Find another waiting user
    others = [u for u in waiting_queue if u['sid'] != sid]
    if others:
        partner = others[0]
        waiting_queue.remove(partner)

        room_id = str(uuid.uuid4())
        active_rooms[room_id] = {
            'users': [username, partner['username']],
            'sids':  [sid, partner['sid']]
        }
        sid_info[sid]['room_id'] = room_id
        if partner['sid'] in sid_info:
            sid_info[partner['sid']]['room_id'] = room_id

        # Join both sids into the room
        join_room(room_id)
        socketio.server.enter_room(partner['sid'], room_id, namespace='/')

        emit('match_found', {'room_id': room_id, 'partner': partner['username']}, to=sid)
        emit('match_found', {'room_id': room_id, 'partner': username},            to=partner['sid'])
    else:
        waiting_queue.append({'sid': sid, 'username': username})
        emit('searching', {})

# ---------- SOCKET: cancel_match ----------
@socketio.on('cancel_match')
def on_cancel_match():
    sid = request.sid
    global waiting_queue
    waiting_queue = [u for u in waiting_queue if u['sid'] != sid]
    emit('search_cancelled', {})

# ---------- SOCKET: send_message ----------
@socketio.on('send_message')
def on_send_message(data):
    sid     = request.sid
    room_id = data.get('room_id', '')
    content = data.get('content', '').strip()
    sender  = sid_info.get(sid, {}).get('username', 'Unknown')

    if not content or room_id not in active_rooms:
        return

    conn = get_db(); c = conn.cursor()
    c.execute("INSERT INTO messages (room_id, sender, content) VALUES (?, ?, ?)",
              (room_id, sender, content))
    conn.commit(); conn.close()

    emit('receive_message', {'sender': sender, 'content': content}, room=room_id)

# ---------- SOCKET: end_chat ----------
@socketio.on('end_chat')
def on_end_chat(data):
    sid     = request.sid
    room_id = data.get('room_id', '')
    if room_id in active_rooms:
        emit('partner_left', room=room_id, include_self=False)
        del active_rooms[room_id]
    leave_room(room_id)
    if sid in sid_info:
        sid_info[sid]['room_id'] = None

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 3000))
    socketio.run(app, host='0.0.0.0', port=port, debug=False, allow_unsafe_werkzeug=True)


# ---------- DATABASE SETUP ----------
def get_db():
    conn = sqlite3.connect('app.db')
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    conn = get_db()
    cursor = conn.cursor()

    # user table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE,
            password TEXT
        )
    ''')

    # per-user counter table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS counters (
            user_id INTEGER PRIMARY KEY,
            value INTEGER DEFAULT 0,
            FOREIGN KEY (user_id) REFERENCES users(id)
        )
    ''')

    # insert default admin user
    cursor.execute("INSERT OR IGNORE INTO users (username, password) VALUES ('admin', '1234')")
    cursor.execute('''
        INSERT OR IGNORE INTO counters (user_id, value)
        SELECT id, 0 FROM users WHERE username='admin'
    ''')

    conn.commit()
    conn.close()

init_db()

def get_or_create_counter(cursor, username):
    """Return the counter value for a user, creating it at 0 if missing."""
    cursor.execute("SELECT id FROM users WHERE username=?", (username,))
    user = cursor.fetchone()
    if not user:
        return None
    user_id = user['id']
    cursor.execute("INSERT OR IGNORE INTO counters (user_id, value) VALUES (?, 0)", (user_id,))
    cursor.execute("SELECT value FROM counters WHERE user_id=?", (user_id,))
    return cursor.fetchone()['value']

# ---------- LOGIN ----------
@app.route('/login', methods=['POST'])
def login():
    data = request.json
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT * FROM users WHERE username=? AND password=?",
                   (data['username'], data['password']))
    user = cursor.fetchone()

    conn.close()

    if user:
        return jsonify({"success": True, "message": "Login successful"})
    else:
        return jsonify({"success": False, "message": "Invalid username or password"}), 401

# ---------- SIGNUP ----------
@app.route('/signup', methods=['POST'])
def signup():
    data = request.json
    username = data.get('username', '').strip()
    password = data.get('password', '').strip()

    if not username or not password:
        return jsonify({"success": False, "message": "Username and password are required"}), 400

    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT id FROM users WHERE username=?", (username,))
    if cursor.fetchone():
        conn.close()
        return jsonify({"success": False, "message": "Username already taken"}), 409

    cursor.execute("INSERT INTO users (username, password) VALUES (?, ?)", (username, password))
    user_id = cursor.lastrowid
    cursor.execute("INSERT INTO counters (user_id, value) VALUES (?, 0)", (user_id,))
    conn.commit()
    conn.close()

    return jsonify({"success": True, "message": "Account created successfully"})

# ---------- GET COUNTER ----------
@app.route('/counter', methods=['GET'])
def get_counter():
    username = request.args.get('username', '')
    conn = get_db()
    cursor = conn.cursor()

    value = get_or_create_counter(cursor, username)
    conn.commit()
    conn.close()

    if value is None:
        return jsonify({"error": "User not found"}), 404

    return jsonify({"value": value})

# ---------- INCREMENT ----------
@app.route('/increment', methods=['POST'])
def increment():
    data = request.json
    username = data.get('username', '')
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT id FROM users WHERE username=?", (username,))
    user = cursor.fetchone()
    if not user:
        conn.close()
        return jsonify({"error": "User not found"}), 404

    cursor.execute("UPDATE counters SET value = value + 1 WHERE user_id=?", (user['id'],))
    conn.commit()
    cursor.execute("SELECT value FROM counters WHERE user_id=?", (user['id'],))
    value = cursor.fetchone()['value']
    conn.close()

    return jsonify({"value": value})

# ---------- DECREMENT ----------
@app.route('/decrement', methods=['POST'])
def decrement():
    data = request.json
    username = data.get('username', '')
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT id FROM users WHERE username=?", (username,))
    user = cursor.fetchone()
    if not user:
        conn.close()
        return jsonify({"error": "User not found"}), 404

    cursor.execute("UPDATE counters SET value = value - 1 WHERE user_id=?", (user['id'],))
    conn.commit()
    cursor.execute("SELECT value FROM counters WHERE user_id=?", (user['id'],))
    value = cursor.fetchone()['value']
    conn.close()

    return jsonify({"value": value})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=3000, debug=True)


# ---------- LOGIN ----------
@app.route('/login', methods=['POST'])
def login():
    data = request.json
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT * FROM users WHERE username=? AND password=?",
                   (data['username'], data['password']))
    user = cursor.fetchone()

    conn.close()

    if user:
        return jsonify({"success": True, "message": "Login successful"})
    else:
        return jsonify({"success": False, "message": "Invalid username or password"}), 401

# ---------- SIGNUP ----------
@app.route('/signup', methods=['POST'])
def signup():
    data = request.json
    username = data.get('username', '').strip()
    password = data.get('password', '').strip()

    if not username or not password:
        return jsonify({"success": False, "message": "Username and password are required"}), 400

    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT id FROM users WHERE username=?", (username,))
    existing = cursor.fetchone()

    if existing:
        conn.close()
        return jsonify({"success": False, "message": "Username already taken"}), 409

    cursor.execute("INSERT INTO users (username, password) VALUES (?, ?)", (username, password))
    conn.commit()
    conn.close()

    return jsonify({"success": True, "message": "Account created successfully"})

# ---------- GET COUNTER ----------
@app.route('/counter', methods=['GET'])
def get_counter():
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("SELECT value FROM counter WHERE id=1")
    value = cursor.fetchone()[0]

    conn.close()

    return jsonify({"value": value})

# ---------- INCREMENT ----------
@app.route('/increment', methods=['POST'])
def increment():
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("UPDATE counter SET value = value + 1 WHERE id=1")
    conn.commit()

    cursor.execute("SELECT value FROM counter WHERE id=1")
    value = cursor.fetchone()[0]

    conn.close()

    return jsonify({"value": value})

# ---------- DECREMENT ----------
@app.route('/decrement', methods=['POST'])
def decrement():
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute("UPDATE counter SET value = value - 1 WHERE id=1")
    conn.commit()

    cursor.execute("SELECT value FROM counter WHERE id=1")
    value = cursor.fetchone()[0]

    conn.close()

    return jsonify({"value": value})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=3000, debug=True)