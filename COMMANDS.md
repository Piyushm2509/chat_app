# Run Commands

## Backend (Flask)

```bash
lsof -ti tcp:3000 | xargs kill -9 2>/dev/null; cd /Users/212630/Desktop/fullstack_counter/backend && python3 app.py
```

## Frontend (Flutter Android Emulator)

```bash
cd /Users/212630/Desktop/fullstack_counter/frontend
flutter run -d emulator-5554
```

---

> Run backend first, then frontend.  
> Default login: **admin** / **1234**
