#!/usr/bin/env python3
"""Run the shipped exporter against a simulated procfs ring and real UDP loopback."""
import json
import os
from pathlib import Path
import signal
import socket
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
BUILD = Path(sys.argv.pop(1)).resolve()
DAEMON = ROOT / 'root/usr/libexec/rtl9617c-audit-syslog'
STUB = """
import { readfile } from 'fs';
export function cursor() {
    let conf = json(readfile(getenv('RTL9617C_RUN_DIR') + '/config'));
    return {
        load: (pkg) => true,
        get_all: (pkg, section) => conf[section],
        foreach: (pkg, kind, cb) => {
            if (kind == 'audit_device') cb({ mac: 'aa:bb:cc:dd:ee:50', name: '客厅电视' });
        }
    };
};
"""


def row(seq, source='quic_sni'):
    return (f'{seq}\t1700000200\t4\t17\t192.168.2.50\t51234\t192.0.2.1\t443\t'
            f'aa:bb:cc:dd:ee:50\t-1\t{source}\t7\tcat_04002\tBilibili\tvideo.example\t1280\n')


class Exporter(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.env = dict(os.environ, RTL9617C_RUN_DIR=tmp.name, RTL9617C_DPI_PROC=tmp.name)
        self.cmd = [str(BUILD / 'ucode'), '-L', str(self.dir / '*.uc'), '-L', str(BUILD / '*.so'),
                    '-L', str(ROOT / 'root/usr/share/ucode/*.uc'), str(DAEMON)]
        (self.dir / 'uci.uc').write_text(STUB)
        (self.dir / 'syslog.active').write_text('session-A')
        self.ring = self.dir / 'audit_log'
        self.ring.write_text(row(12) + row(11))
        self.proc = None
        self.addCleanup(self.stop)

    def receiver(self, v6=False):
        self.sock = socket.socket(socket.AF_INET6 if v6 else socket.AF_INET, socket.SOCK_DGRAM)
        self.addCleanup(self.sock.close)
        self.sock.bind(('::1' if v6 else '127.0.0.1', 0))
        self.sock.settimeout(3)
        return self.sock.getsockname()[:2]

    def config(self, address, audit=True, **options):
        cfg = dict(enabled=True, server=address[0], port=address[1], interval_ms=500,
                   hostname='router-test', source=['quic_sni'])
        cfg.update(options)
        (self.dir / 'config').write_text(json.dumps(dict(syslog=cfg, audit=dict(enabled=audit))))

    def start(self):
        self.proc = subprocess.Popen(self.cmd, env=self.env)

    def stop(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            self.proc.wait(timeout=3)

    def publish(self, rows):
        tmp = self.dir / 'new'
        tmp.write_text(rows)
        tmp.replace(self.ring)

    def wait(self, predicate, timeout=5):
        end = time.monotonic() + timeout
        state = {}
        while time.monotonic() < end:
            self.assertIsNone(self.proc.poll(), 'exporter exited prematurely')
            try:
                state = json.loads((self.dir / 'syslog.json').read_text())
                if predicate(state):
                    return state
            except FileNotFoundError:
                pass
            time.sleep(.025)
        self.fail(f'stale status {state}')

    def receive(self):
        packet = self.sock.recv(2048).decode()
        self.assertNotIn('\n', packet)
        return packet

    def test_tail_filter_resume_and_reset(self):
        self.config(self.receiver())
        self.start()
        self.wait(lambda s: s['last_seq'] == 12)
        self.publish(row(15) + row(14, 'audit_dns') + row(13) + row(12))
        for seq in (13, 15):
            pkt = self.receive()
            self.assertTrue(pkt.startswith('<174>1 2023-11-14T22:16:40Z router-test rtl9617c-audit - DPI - '))
            event = json.loads(pkt.split(' - DPI - ')[1])
            self.assertEqual(event['seq'], seq)
            self.assertEqual(event['bytes_at_event'], 1280)
            for hidden in ('host', 'src', 'dst', 'mac', 'device'):
                self.assertNotIn(hidden, event)
        st = self.wait(lambda s: s['stats']['sent'] == 2)
        self.assertEqual(st['stats']['filtered'], 1)
        self.stop()
        self.publish(row(18) + row(17))
        self.start()
        self.assertEqual([json.loads(self.receive().split(' - DPI - ')[1])['seq'] for _ in range(2)], [17, 18])
        self.assertEqual(self.wait(lambda s: s['last_seq'] == 18)['stats']['missed'], 1)
        self.proc.send_signal(signal.SIGUSR1)
        self.wait(lambda s: s['stats']['sent'] == 0 and s['last_seq'] == 18)
        self.ring.unlink()
        time.sleep(.65)
        self.publish(row(1))
        self.assertEqual(json.loads(self.receive().split(' - DPI - ')[1])['seq'], 1)
        self.assertGreaterEqual(self.wait(lambda s: s['last_seq'] == 1)['stats']['read_errors'], 1)
        (self.dir / 'syslog.active').unlink()
        self.assertEqual(self.proc.wait(timeout=3), 0)

    def test_ipv6_text_alias_and_test_message(self):
        self.config(self.receiver(True), format='rfc3164', include_device_name=True,
                    include_src_ip=True, include_domain=True, include_mac=True)
        subprocess.run(self.cmd + ['test'], env=self.env, check=True, timeout=3)
        pkt = self.receive()
        self.assertIn('syslog_test', pkt)
        self.assertNotIn('video.example', pkt)
        self.start()
        self.wait(lambda s: s['last_seq'] == 12)
        self.publish(row(13))
        pkt = self.receive()
        for value in ('<174>', 'router-test rtl9617c-audit:', '客厅电视', '192.168.2.50', 'video.example'):
            self.assertIn(value, pkt)

    def test_queue_limits_backoff_recovery_and_purge(self):
        # A local socket failure cannot reliably be provoked by closing a UDP listener.
        # Substitute just the socket module. No packet leaves this process.
        (self.dir / 'socket.uc').write_text("""
import { access } from 'fs';
export const AF_INET = 2, AF_INET6 = 10, SOCK_DGRAM = 2, SOCK_NONBLOCK = 4, MSG_DONTWAIT = 8;
export function create(family, flags) {
    return {
        send: (msg, how, dest) => access(getenv('RTL9617C_RUN_DIR') + '/up', 'r') ? length(msg) : null,
        close: () => true
    };
};
""")
        (self.dir / 'fs.so').symlink_to(BUILD / 'fs.so')
        self.cmd[4] = str(self.dir / '*.so')
        self.config(('127.0.0.1', 514))
        self.start()
        self.wait(lambda s: s['last_seq'] == 12)
        self.publish(''.join(row(i) for i in range(4108, 12, -1)))
        s = self.wait(lambda s: s['last_seq'] == 4108)
        self.assertEqual(s['stats']['failed'], 1)
        self.assertEqual(s['pending'], 1024)
        self.assertLessEqual(s['pending_bytes'], 524288)
        self.assertEqual(s['stats']['dropped'], 4096 - s['pending'])
        (self.dir / 'up').touch()
        s = self.wait(lambda s: s['pending'] == 0)
        self.assertEqual(s['stats']['sent'], 1024)
        (self.dir / 'up').unlink()
        self.publish(row(4109) + row(4108))
        self.wait(lambda s: s['pending'] == 1)
        self.publish('')
        self.proc.send_signal(signal.SIGUSR2)
        self.wait(lambda s: s['pending'] == 0)
        (self.dir / 'up').touch()
        self.publish(row(4110))
        s = self.wait(lambda s: s['last_seq'] == 4110)
        self.assertEqual(s['stats']['sent'], 1025)
        self.stop()
        # A new authorization session never replays records from the disabled period.
        (self.dir / 'syslog.active').write_text('session-B')
        self.publish(row(4130))
        self.start()
        s = self.wait(lambda s: s['last_seq'] == 4130)
        self.assertEqual(s['stats']['sent'], 0)

    def test_disabled_and_changed_collector(self):
        addr = self.receiver()
        for audit, enabled in ((False, True), (True, False)):
            self.config(addr, audit=audit, enabled=enabled)
            for cmd in (self.cmd, self.cmd + ['test']):
                self.assertNotEqual(subprocess.run(cmd, env=self.env, timeout=3).returncode, 0)
        self.config(addr)
        self.start()
        self.wait(lambda s: s['last_seq'] == 12)
        self.stop()
        self.publish(row(20) + row(19))
        self.config(self.receiver())
        self.start()
        self.wait(lambda s: s['last_seq'] == 20)
        self.publish(row(21) + row(20))
        self.assertEqual(json.loads(self.receive().split(' - DPI - ')[1])['seq'], 21)


if __name__ == '__main__':
    unittest.main(verbosity=2)
