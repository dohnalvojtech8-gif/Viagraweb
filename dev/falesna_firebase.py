#!/usr/bin/env python3
"""Napodobenina Firebase Authentication pro zkoušku přihlášení (dev/test_ucet.gd).

Navíc umí /potvrd?email=..., což je klik na odkaz v e-mailu, /propadni, které
zneplatní všechny průkazy, a /stav, který vypíše účty a odeslané e-maily.
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

users, mails, tokens = {}, [], {}
count = 0


def token_for(email):
    global count
    count += 1
    tokens[f"id{count}"] = email
    return f"id{count}"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, data, status=200):
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def fail(self, code):
        self.answer({"error": {"code": 400, "message": code}}, 400)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/potvrd":
            users[parse_qs(url.query)["email"][0]]["emailVerified"] = True
        elif url.path == "/propadni":
            tokens.clear()
        self.answer({"users": users, "mails": mails})

    def do_POST(self):
        raw = self.rfile.read(int(self.headers["Content-Length"])).decode()
        what = urlparse(self.path).path.split(":")[-1]
        if what == "/token":
            email = parse_qs(raw)["refresh_token"][0].removeprefix("obnova-")
            if email not in users:
                return self.fail("USER_NOT_FOUND")
            return self.answer({"id_token": token_for(email), "refresh_token": "obnova-" + email})
        d = json.loads(raw)
        if what == "signUp":
            if d["email"] in users:
                return self.fail("EMAIL_EXISTS")
            users[d["email"]] = {"email": d["email"], "emailVerified": False, "password": d["password"]}
        elif what == "signInWithPassword":
            if users.get(d["email"], {}).get("password") != d["password"]:
                return self.fail("INVALID_LOGIN_CREDENTIALS")
        if what in ("signUp", "signInWithPassword"):
            return self.answer({"idToken": token_for(d["email"]), "refreshToken": "obnova-" + d["email"]})
        if d.get("requestType") == "PASSWORD_RESET":
            if d["email"] not in users:
                return self.fail("EMAIL_NOT_FOUND")
            mails.append(["PASSWORD_RESET", d["email"], self.headers["X-Firebase-Locale"]])
            return self.answer({"email": d["email"]})
        email = tokens.get(d["idToken"])
        if email is None:
            return self.fail("INVALID_ID_TOKEN")
        if what == "update":
            users[email]["displayName"] = d["displayName"]
        elif what == "delete":
            del users[email]
        elif what == "sendOobCode":
            mails.append(["VERIFY_EMAIL", email, self.headers["X-Firebase-Locale"]])
        elif what == "lookup":
            return self.answer({"users": [{k: v for k, v in users[email].items() if k != "password"}]})
        self.answer({})


HTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 9099), Handler).serve_forever()
