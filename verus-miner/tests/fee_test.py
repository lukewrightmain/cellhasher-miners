"""Runs the miner against two pretend pools and checks when it mines for whom.

fee_test.py MINER, where MINER was built with FEE_PERIOD=20, FEE_SLICE=4 and FEE_URL=stratum+tcp://127.0.0.1:5002.
"""
import json, os, pty, socketserver, subprocess, sys, threading, time

USER, FEE = "RTestUserWallet.phone1", "RQJGcvqboXdDme3r2VKzaYViUnj6P8yQJz.Cellhasher"
log = []  # (seconds, port, event, user)
start = time.time()


class Pool(socketserver.StreamRequestHandler):
    def send(self, msg):
        self.wfile.write((json.dumps(msg) + "\n").encode())

    def handle(self):
        port = self.server.server_address[1]
        user = None
        try:
            for line in self.rfile:
                m = json.loads(line)
                if m["method"] == "mining.subscribe":
                    self.send({"id": m["id"], "result": [None, "%08x" % port], "error": None})
                elif m["method"] == "mining.authorize":
                    user = m["params"][0]
                    log.append((time.time() - start, port, "login", user))
                    self.send({"id": m["id"], "result": True, "error": None})
                    self.send({"id": None, "method": "mining.set_target", "params": ["0000" + "f" * 60]})
                    solution = "09000000" + "00" * 1340
                    self.send({"id": None, "method": "mining.notify", "params": [
                        "%x" % port, "04000100", "11" * 32, "22" * 32, "33" * 32,
                        "%08x" % int(time.time()), "ffff0f1e", True, solution]})
                elif m["method"] == "mining.submit":
                    log.append((time.time() - start, port, "share", m["params"][0]))
                    self.send({"id": m["id"], "result": True, "error": None})
                else:
                    self.send({"id": m["id"], "result": False, "error": None})
        except (ConnectionError, ValueError):
            pass
        log.append((time.time() - start, port, "left", user))


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = daemon_threads = True


def serve(port):
    s = Server(("127.0.0.1", port), Pool)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s


def run(seconds):
    log.clear()
    cmd = os.environ.get("RUNNER", "").split() + [sys.argv[1], "-a", "verus", "-o", "stratum+tcp://127.0.0.1:5001",
                                                  "-u", USER, "-p", "x", "-t", "2", "--no-color"]
    # a terminal, so the miner writes its log line by line
    master, slave = pty.openpty()
    p = subprocess.Popen(cmd, stdout=slave, stderr=slave)
    os.close(slave)
    chunks = []

    def read():
        try:
            while data := os.read(master, 65536):
                chunks.append(data)
        except OSError:
            pass

    reader = threading.Thread(target=read)
    reader.start()
    time.sleep(seconds)
    p.kill()
    p.wait()
    reader.join()
    out = b"".join(chunks).decode(errors="replace")
    print("\n".join(l for l in out.splitlines() if "accepted" not in l))
    for e in log:
        if e[2] != "share":
            print("%6.1f  %d  %-5s %s" % e)
    return out


serve(5001)
fee_pool = serve(5002)
out = run(65)
assert "1% of mining time" in out and "RQJGcvqboXdDme3r2VKzaYViUnj6P8yQJz" in out, "fee not shown at start"
assert "VerusHash 2.3 (solution version 9)" in out
logins = [e for e in log if e[2] == "login"]
assert {e[3] for e in logins if e[1] == 5001} == {USER}
assert {e[3] for e in logins if e[1] == 5002} == {FEE}
starts = [e[0] for e in logins if e[1] == 5002]
ends = [e[0] for e in log if e[1] == 5002 and e[2] == "left"]
assert len(starts) >= 3, starts
for a, b in zip(starts, starts[1:]):
    assert 18.5 < b - a < 21.5, ("time between fee slices", b - a)
for a, b in zip(starts, ends):
    assert 2.5 < b - a < 5.5, ("length of a fee slice", b - a)
shares = [e for e in log if e[2] == "share"]
assert any(e[1] == 5001 for e in shares) and any(e[1] == 5002 for e in shares)
crossed = [e for e in shares if (e[1] == 5002) != (e[3] == FEE)]
assert len(crossed) <= 2, crossed
print("fee slices: PASS")

fee_pool.shutdown()
fee_pool.server_close()
out = run(30)
assert "pool not reachable, back to your pool" in out
times = sorted(e[0] for e in log if e[1] == 5001 and e[2] == "share")
gap = max(b - a for a, b in zip(times, times[1:]))
assert gap < 5, ("mining stopped while the fee pool was down", gap)
assert {e[3] for e in log} == {USER}
print("fee pool down: PASS")
