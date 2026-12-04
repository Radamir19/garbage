"""Локальный API и сервер готовой Flutter Web-сборки. Python 3.8+."""
import argparse
import json
import secrets
import threading
import time
from dataclasses import dataclass
from http import HTTPStatus
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


WEB_ROOT = Path(__file__).resolve().parent / "build" / "web"
ACCESS_TTL = 5 * 60
REFRESH_TTL = 30 * 60
EMAIL = "student@example.test"
PASSWORD = "flutter11"
PROFILE = {"name": "Мария Орлова", "group": "ФЛ-21", "course": "Сетевые приложения"}


@dataclass
class Session:
    access: str
    refresh: str
    access_until: float
    refresh_until: float
    revoked: bool = False

    def tokens(self):
        return {"access_token": self.access, "refresh_token": self.refresh}


class SessionStore:
    """Все операции вызываются под одним lock, включая проверку и ротацию."""
    def __init__(self):
        self.by_access = {}
        self.by_refresh = {}
        self.lock = threading.Lock()

    def save(self, session):
        self.by_access[session.access] = session
        self.by_refresh[session.refresh] = session

    def remove(self, session):
        self.by_access.pop(session.access, None)
        self.by_refresh.pop(session.refresh, None)

    def issue(self, now, refresh_until):
        session = Session(secrets.token_urlsafe(24), secrets.token_urlsafe(32),
                          now + ACCESS_TTL, refresh_until)
        self.save(session)
        return session.tokens()

    def handle(self, method, path, data, access):
        now = time.monotonic()
        with self.lock:
            if method == "POST" and path == "/api/login":
                if data.get("email") != EMAIL or data.get("password") != PASSWORD:
                    return 401, {"error": "invalid_credentials"}
                for old in list(self.by_refresh.values()):
                    if max(old.refresh_until, old.access_until) <= now:
                        self.remove(old)
                return 200, self.issue(now, now + REFRESH_TTL)

            # Текущий access может опознать сессию для локальных демо-кнопок
            # и после истечения. Для доступа к профилю проверяется и срок.
            session = self.by_access.get(access)
            if method == "GET" and path == "/api/me":
                if session is None:
                    return 401, {"error": "invalid_access"}
                if now >= session.access_until:
                    return 401, {"error": "access_expired"}
                return 200, PROFILE

            if method == "POST" and path in ("/demo/expire", "/demo/revoke"):
                if session is None:
                    return 401, {"error": "invalid_access"}
                if path == "/demo/expire":
                    session.access_until = now
                else:
                    session.revoked = True
                return 204, None

            if method == "POST" and path in ("/api/refresh", "/api/logout"):
                refresh = data.get("refresh_token")
                session = self.by_refresh.get(refresh) if isinstance(refresh, str) else None
                if path == "/api/logout":
                    if session is not None:
                        self.remove(session)
                    return 204, None
                if session is None:
                    return 401, {"error": "invalid_refresh"}
                self.remove(session)
                if session.revoked or now >= session.refresh_until:
                    return 401, {"error": "invalid_refresh"}
                # Ротация сохраняет исходный крайний срок обновления сессии.
                return 200, self.issue(now, session.refresh_until)
            return 404, {"error": "not_found"}


class Handler(SimpleHTTPRequestHandler):
    server_version = "SessionDemo/1.0"
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      ".wasm": "application/wasm", ".mjs": "text/javascript"}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(WEB_ROOT), **kwargs)

    def end_headers(self):
        origin = self.headers.get("Origin", "")
        try:
            url = urlsplit(origin)
            local = url.scheme == "http" and url.hostname in ("localhost", "127.0.0.1", "::1")
        except ValueError:
            local = False
        if local:
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Vary", "Origin")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        super().end_headers()

    def reply(self, status, payload=None):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else b""
        self.send_response(status)
        self.send_header("Cache-Control", "no-store")
        if status != 204:
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
        if status == 401 and urlsplit(self.path).path == "/api/me":
            self.send_header("WWW-Authenticate", 'Bearer realm="session-demo", error="invalid_token"')
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_OPTIONS(self):
        self.reply(204)

    def dispatch(self, data):
        scheme, _, value = self.headers.get("Authorization", "").partition(" ")
        access = value if scheme.lower() == "bearer" else ""
        self.reply(*self.server.sessions.handle(self.command, urlsplit(self.path).path, data, access))

    def do_GET(self):
        path = urlsplit(self.path).path
        if path.startswith(("/api/", "/demo/")):
            self.dispatch({})
        elif path == "/" and not (WEB_ROOT / "index.html").is_file():
            self.reply(503, {"error": "Нет build/web. Выполните flutter build web."})
        else:
            super().do_GET()

    def do_POST(self):
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if size < 0 or size > 16384:
                self.reply(413, {"error": "body_too_large"})
                return
            data = json.loads(self.rfile.read(size).decode("utf-8")) if size else {}
            if not isinstance(data, dict):
                raise ValueError("JSON object expected")
        except (ValueError, UnicodeError):
            self.reply(400, {"error": "invalid_json"})
            return
        self.dispatch(data)

    def list_directory(self, path):
        self.send_error(HTTPStatus.NOT_FOUND)
        return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765, help="порт HTTP (по умолчанию 8765)")
    port = parser.parse_args().port
    try:
        server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    except OSError as error:
        parser.exit(1, f"Не удалось открыть порт {port}: {error}. Выберите другой через --port.\n")
    server.sessions = SessionStore()
    with server:
        print(f"Откройте http://127.0.0.1:{server.server_port}  |  Для остановки нажмите Ctrl+C", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
