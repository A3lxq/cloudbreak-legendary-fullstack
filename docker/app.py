"""
Nimbus Freight -- the "fullstack" finale. Flask app, port 5000
(published). Synthesizes two of this game's own earlier techniques
into one chain: a real exposed .git directory (same mechanic as
cloudbreak-beginner-gitleak) leaks a cloud-style access key that was
removed from HEAD but still recoverable from history, then that key
unlocks a small internal vault service reachable only via this app's
own SSRF-vulnerable /fetch endpoint (same mechanic as
cloudbreak-intermediate-metadata).
"""
import os
import requests
from flask import Flask, request, Response, render_template

from generate_flags import flag_for

SECRET = os.environ["CTF_SECRET"]

app = Flask(__name__, template_folder="templates", static_folder="static")


def flag(n):
    return flag_for(SECRET, n)


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/docs")
def docs():
    return render_template("docs.html", flag1=flag(1))


@app.route("/changelog")
def changelog():
    return render_template("changelog.html", flag2=flag(2))


@app.route("/fetch")
def fetch():
    # INTENTIONALLY VULNERABLE: SSRF, same weak "localhost" substring
    # filter every other box in this game uses -- 127.0.0.1 sails
    # straight through.
    url = request.args.get("url", "")
    if "localhost" in url.lower():
        return Response("Blocked: internal URLs are not allowed.", status=400)
    try:
        resp = requests.get(url, timeout=10)
        return Response(resp.text[:4000], mimetype="text/plain")
    except Exception as e:
        return Response(f"Fetch failed: {e}", status=502, mimetype="text/plain")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
