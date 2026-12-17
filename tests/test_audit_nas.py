#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""End-to-end host test for rtl9617c-audit-nas against a local HTTP WebDAV server."""

import base64
import gzip
import http.server
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import urllib.parse


class MockWebDAVHandler(http.server.BaseHTTPRequestHandler):
    root_dir = None
    expected_auth = None
    requests_log = []

    def log_message(self, fmt, *args):
        pass

    def _check_auth(self):
        if self.expected_auth:
            hdr = self.headers.get("Authorization", "")
            if hdr != "Basic " + self.expected_auth:
                self.send_response(401)
                self.send_header("WWW-Authenticate", 'Basic realm="MockNAS"')
                self.end_headers()
                return False
        return True

    def _local_path(self):
        rel = urllib.parse.unquote(self.path).lstrip("/")
        full = os.path.normpath(os.path.join(self.root_dir, rel))
        if not full.startswith(os.path.normpath(self.root_dir)):
            return None
        return full

    def do_MKCOL(self):
        self.requests_log.append(("MKCOL", self.path))
        if not self._check_auth():
            return
        p = self._local_path()
        if not p:
            self.send_response(403)
            self.end_headers()
            return
        if os.path.isdir(p):
            self.send_response(405)
            self.end_headers()
            return
        parent = os.path.dirname(p.rstrip("/"))
        if not os.path.isdir(parent):
            self.send_response(409)
            self.end_headers()
            return
        os.makedirs(p, exist_ok=True)
        self.send_response(201)
        self.end_headers()

    def do_PUT(self):
        self.requests_log.append(("PUT", self.path))
        if not self._check_auth():
            return
        p = self._local_path()
        if not p or not os.path.isdir(os.path.dirname(p)):
            self.send_response(409)
            self.end_headers()
            return
        length = int(self.headers.get("Content-Length", "0"))
        data = self.rfile.read(length)
        with open(p, "wb") as f:
            f.write(data)
        self.send_response(201)
        self.end_headers()

    def do_DELETE(self):
        self.requests_log.append(("DELETE", self.path))
        if not self._check_auth():
            return
        p = self._local_path()
        if not p or not os.path.exists(p):
            self.send_response(404)
            self.end_headers()
            return
        if os.path.isdir(p):
            shutil.rmtree(p)
        else:
            os.unlink(p)
        self.send_response(204)
        self.end_headers()

    def do_PROPFIND(self):
        self.requests_log.append(("PROPFIND", self.path))
        if not self._check_auth():
            return
        p = self._local_path()
        if not p or not os.path.isdir(p):
            self.send_response(404)
            self.end_headers()
            return
        base_href = "/" + urllib.parse.unquote(self.path).strip("/")
        if not base_href.endswith("/"):
            base_href += "/"
        entries = [base_href]
        for name in sorted(os.listdir(p)):
            full = os.path.join(p, name)
            entries.append(base_href + name + ("/" if os.path.isdir(full) else ""))
        body = '<?xml version="1.0" encoding="utf-8"?><D:multistatus xmlns:D="DAV:">' + "".join(
            f"<D:response><D:href>{h}</D:href></D:response>" for h in entries
        ) + "</D:multistatus>"
        raw = body.encode("utf-8")
        self.send_response(207)
        self.send_header("Content-Type", "application/xml; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)


def main():
    if len(sys.argv) < 3:
        sys.exit("Usage: test_audit_nas.py <ucode_bin> <ucode_lib_dir>")
    ucode_bin = sys.argv[1]
    ucode_lib = sys.argv[2]
    repo = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    nas_bin = os.path.join(repo, "root/usr/libexec/rtl9617c-audit-nas")

    tmp = tempfile.mkdtemp(prefix="test-audit-nas-")
    try:
        dav_root = os.path.join(tmp, "dav")
        run_dir = os.path.join(tmp, "run")
        spool_dir = os.path.join(tmp, "spool")
        proc_dir = os.path.join(tmp, "proc")
        stub_dir = os.path.join(tmp, "stubs")
        os.makedirs(os.path.join(dav_root, "audit", "2024-01"), exist_ok=True)
        os.makedirs(run_dir, exist_ok=True)
        os.makedirs(spool_dir, exist_ok=True)
        os.makedirs(proc_dir, exist_ok=True)
        os.makedirs(stub_dir, exist_ok=True)

        # Pre-seed an expired archive AND an unrelated user file that must NEVER be deleted
        expired_file = os.path.join(dav_root, "audit", "2024-01", "audit-PT1500-20240110-033000.jsonl.gz")
        with gzip.open(expired_file, "wb") as gf:
            gf.write(b'{"seq":1}\n')
        keep_user_file = os.path.join(dav_root, "audit", "important-backup.tar.gz")
        with open(keep_user_file, "wb") as uf:
            uf.write(b"keep-me")

        # Sample DPI audit_log lines (newest first)
        with open(os.path.join(proc_dir, "audit_log"), "w", encoding="utf-8") as af:
            af.write("202\t1797500100\t4\t6\t192.168.2.50\t52002\t1.1.1.1\t443\taa:bb:cc:dd:ee:01\t-2\ttls_sni\t6\tcat_im\tWeChat\tblocked.example.com\t1500\n")
            af.write("201\t1797500090\t4\t6\t192.168.2.50\t52001\t8.8.8.8\t443\taa:bb:cc:dd:ee:01\t5\tquic_sni\t7\tcat_vid\tBilibili\tupos.bilivideo.com\t2400\n")

        MockWebDAVHandler.root_dir = dav_root
        MockWebDAVHandler.expected_auth = base64.b64encode(b"nasuser:pass\"123").decode("ascii")
        MockWebDAVHandler.requests_log = []
        srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), MockWebDAVHandler)
        port = srv.server_address[1]
        t = threading.Thread(target=srv.serve_forever, daemon=True)
        t.start()

        # uci stub for host ucode execution
        uci_cfg = {
            "rtl9617c_qos_v2": {"audit": {"enabled": "1"}},
            "rtl9617c_audit_nas": {
                "nas": {
                    "enabled": "1",
                    "ram_max_entries": "32768",
                    "url": f"http://127.0.0.1:{port}/audit",
                    "username": "nasuser",
                    "password": 'pass"123',
                    "schedule_mode": "daily",
                    "daily_time": "03:30",
                    "format": "jsonl_gz",
                    "subdir_layout": "monthly",
                    "retain_days": "30",
                    "hostname": "PT1500-TEST",
                    "include_mac": "1",
                    "include_device_name": "1",
                    "include_src_ip": "1",
                    "include_dst_ip": "1",
                    "include_domain": "1",
                    "include_category": "1",
                    "source": ["tls_sni", "quic_sni", "http_host", "audit_sni", "audit_dns"],
                }
            },
        }
        with open(os.path.join(stub_dir, "uci.uc"), "w", encoding="utf-8") as sf:
            sf.write(
                f"const DATA = {json.dumps(uci_cfg)};\n"
                "export function cursor() {\n"
                "  return {\n"
                "    load: () => true,\n"
                "    get_all: (p, s) => (DATA[p] && DATA[p][s]) || null,\n"
                "    foreach: () => {}\n"
                "  };\n"
                "};\n"
            )

        env = os.environ.copy()
        env["RTL9617C_RUN_DIR"] = run_dir
        env["RTL9617C_AUDIT_SPOOL_DIR"] = spool_dir
        env["RTL9617C_DPI_PROC"] = proc_dir
        env["RTL9617C_NO_SYSLOG"] = "1"

        def run_nas(cmd):
            return subprocess.run(
                [ucode_bin, "-L", os.path.join(ucode_lib, "*.so"),
                 "-L", os.path.join(stub_dir, "*.uc"),
                 "-L", os.path.join(repo, "root/usr/share/ucode/*.uc"),
                 nas_bin, cmd],
                env=env, capture_output=True, text=True, check=False
            )

        # 1. Test WebDAV probe (MKCOL + PUT + DELETE)
        r1 = run_nas("test")
        assert r1.returncode == 0, f"test failed: rc={r1.returncode} out={r1.stdout} err={r1.stderr}"
        j1 = json.loads(r1.stdout)
        assert j1["ok"] is True, j1

        # 2. Test batch archive flush + gzipped JSONL + retention pruning
        r2 = run_nas("flush_once")
        assert r2.returncode == 0, f"flush failed: rc={r2.returncode} out={r2.stdout} err={r2.stderr}"
        j2 = json.loads(r2.stdout)
        assert j2["ok"] is True and j2["events"] == 2 and j2["pruned"] == 1, j2

        # Verify uploaded archive exists and decompresses cleanly to chronological JSONL
        uploaded_full = os.path.join(dav_root, "audit", j2["remote_file"])
        assert os.path.isfile(uploaded_full), f"missing uploaded archive {uploaded_full}"
        with gzip.open(uploaded_full, "rt", encoding="utf-8") as gf:
            rows = [json.loads(line) for line in gf if line.strip()]
        assert len(rows) == 2 and rows[0]["seq"] == 201 and rows[1]["seq"] == 202, rows
        assert rows[1]["cos"] == -2 and rows[1]["host"] == "blocked.example.com", rows[1]

        # Verify expired archive was pruned, while unrelated NAS file is untouched
        assert not os.path.exists(expired_file), "expired archive was not pruned!"
        assert os.path.isfile(keep_user_file), "unrelated user file was touched!"

        srv.shutdown()
        print("test_audit_nas.py: WebDAV probe, gzip archive, auth escaping, and retention pruning PASSED")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
