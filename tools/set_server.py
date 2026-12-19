#!/usr/bin/env python3
"""Bake YOUR server address and public key into the client as its defaults.

Reads NA_SERVER_HOST and NA_SERVER_KEY from the environment (or argv[1], argv[2]).
With both empty it does nothing and the client keeps RustDesk's public defaults.
The user can still change the server later in Settings > Network.
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CFG = os.path.join(ROOT, "libs/hbb_common/src/config.rs")
OLD_HOST = 'pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];'
OLD_KEY = re.compile(r'pub const RS_PUB_KEY: &str = "[A-Za-z0-9+/=]+";')


def main():
    host = (sys.argv[1] if len(sys.argv) > 1 else os.environ.get("NA_SERVER_HOST", "")).strip()
    key = (sys.argv[2] if len(sys.argv) > 2 else os.environ.get("NA_SERVER_KEY", "")).strip()
    if not host and not key:
        print("no server configured: keeping upstream defaults")
        return 0
    if not host or not key:
        sys.exit("ERROR: give both the server host and its public key (or neither)")
    if not re.fullmatch(r"[A-Za-z0-9.\-]+(:[0-9]{1,5})?", host):
        sys.exit("ERROR: host must look like example.com or 203.0.113.10 (optionally :port)")
    if not re.fullmatch(r"[A-Za-z0-9+/]{40,48}={0,2}", key):
        sys.exit("ERROR: the key must be the base64 text from the server's id_ed25519.pub file")
    text = open(CFG, encoding="utf-8", newline="").read()
    if text.count(OLD_HOST) != 1 or len(OLD_KEY.findall(text)) != 1:
        sys.exit("ERROR: config.rs does not contain the expected server constants")
    text = text.replace(OLD_HOST, f'pub const RENDEZVOUS_SERVERS: &[&str] = &["{host}"];')
    text = OLD_KEY.sub(f'pub const RS_PUB_KEY: &str = "{key}";', text)
    open(CFG, "w", encoding="utf-8", newline="").write(text)
    print(f"server set to {host}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
