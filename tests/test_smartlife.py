#!/usr/bin/env python3
# X-Seti - Dec 2026 - SmartLife Controller: tests against pretend devices on this computer
#this belongs in tests/test_smartlife.py - Version: 1
"""Usage: python3 tests/test_smartlife.py      (needs tinytuya; touches no real device or settings)"""
import base64, json, os, socket, subprocess, sys, tempfile, threading
import tinytuya
from tinytuya.core import message_helper as mh, header as H, command_types as CT, crypto_helper as ch

KEY = b"0123456789abcdef"
PROG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "contents", "code", "smartlife.py")


def fake(ip, dps):
    """A Tuya 3.3 device: answers 'what is your state' and 'change this'."""
    s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((ip, PORT)); s.listen(8)
    def talk(c):
        buf = b""
        while True:
            try: got = c.recv(4096)
            except OSError: return
            if not got: return
            buf += got
            while len(buf) >= 16:
                size = 16 + int.from_bytes(buf[12:16], "big")
                if len(buf) < size: break
                m, buf = buf[:size], buf[size:]
                seq, cmd, body = int.from_bytes(m[4:8], "big"), int.from_bytes(m[8:12], "big"), m[16:-8]
                if body.startswith(b"3.3"): body = body[15:]
                text = ch.AESCipher(KEY).decrypt(body, False, decode_text=False) if body else b"{}"
                if cmd == CT.CONTROL: dps.update(json.loads(text)["dps"]); out = b""
                else: out = ch.AESCipher(KEY).encrypt(json.dumps({"dps": dps}).encode(), False)
                c.sendall(mh.pack_message(mh.TuyaMessage(seq, cmd, 0, b"\0\0\0\0" + out, 0, True, H.PREFIX_55AA_VALUE, False)))
    def run():
        while True:
            c, _ = s.accept(); threading.Thread(target=talk, args=(c,), daemon=True).start()
    threading.Thread(target=run, daemon=True).start()


with socket.socket() as x: x.bind(("127.0.0.1", 0)); PORT = x.getsockname()[1]
home = tempfile.mkdtemp()
os.mkdir(home + "/mod")
open(home + "/mod/tuya_sharing.py", "w").write('''
import json, os
from types import SimpleNamespace as N
class SharingTokenListener: pass
class Manager:
    def __init__(self, client, code, terminal, endpoint, token, listener):
        self.l = listener
        self.home_repository = N(query_homes=lambda: [N(id="h1")])
        self.device_map = {}
        self.new = lambda: N(id="n" * 20, name="New lamp", local_key="k" * 16, category="dj", product_name="Bulb", sub=False, local_strategy={}, status_range={}, function={})
        mk = lambda i, n, e=True, d=(): N(scene_id=i, home_id="h1", name=n, enabled=e, actions=[{"entity_id": x} for x in d])
        self.scene_repository = N(query_scenes=lambda h: [mk("s1", \'"All Lights"\'), mk("s2", "Hallway Bright", True, ["e" * 20, "e" * 20]), mk("s3", "Old", False)])
        self.user_repository = N(unload=lambda t: open(os.environ["HOME"] + "/pressed", "a").write("unload"))
    class Api:
        def get(self, path, q):
            assert "homeId" in q, "by device, Tuya says everything is online"
            open(os.environ["HOME"] + "/asked", "a").write("x")
            st = json.load(open(os.environ["HOME"] + "/far.json"))
            return {"result": [{"id": i, "online": st["online"], "status": [{"code": k, "value": v} for k, v in st["status"].items()]} for i in (["e" * 20] if "homeId" in q else q["devIds"].split(","))]}
    customer_api = Api()
    def send_commands(self, i, commands):
        f = os.environ["HOME"] + "/far.json"; st = json.load(open(f))
        st["status"].update({c["code"]: json.dumps(c["value"]) if isinstance(c["value"], dict) else c["value"] for c in commands}); json.dump(st, open(f, "w"))
    def update_device_cache(self): self.device_map = {"n" * 20: self.new()}
    def trigger_scene(self, home, scene):
        self.l.update_token({"access_token": "NEWTOKEN"})
        if os.path.exists(os.environ["HOME"] + "/offline"): raise ConnectionError()
        if os.path.exists(os.environ["HOME"] + "/hang"): __import__("time").sleep(60)
        open(os.environ["HOME"] + "/pressed", "a").write(home + scene + " ")
''')
env = {**os.environ, "PYTHONPATH": home + "/mod", "HOME": home, "XDG_RUNTIME_DIR": home, "SMARTLIFE_PORT": str(PORT)}
lamp = {"20": False, "21": "white", "22": 500, "23": 300, "24": "000003e803e8"}
old = {"1": True, "2": "colour", "3": 100, "5": "ff00000000ffff"}
plug = {"1": True, "2": False, "19": 1234}
fake("127.0.0.2", lamp); fake("127.0.0.3", plug); fake("127.0.0.4", old)
B, I = {"type": "Boolean", "set": True}, lambda lo, hi, **k: {"type": "Integer", "set": True, "min": lo, "max": hi, **k}
J, M = {"type": "Json", "set": True}, {"type": "Enum", "set": True, "range": ["white", "colour"]}
dev = lambda i, n, k, ip, c: {"id": i, "name": n, "kind": k, "key": KEY.decode(), "product": "x", "hub": False, "ip": ip, "version": 3.3, "controls": c}
devs = [dev("a" * 20, "Desk lamp", "light", "127.0.0.2", {"switch_led": {**B, "dp": "20"}, "work_mode": {**M, "dp": "21"},
            "bright_value_v2": {**I(10, 1000), "dp": "22"}, "temp_value_v2": {**I(0, 1000), "dp": "23"}, "colour_data_v2": {**J, "dp": "24"}}),
        dev("b" * 20, "Twin plug", "plug", "127.0.0.3", {"switch_1": {**B, "dp": "1"}, "switch_2": {**B, "dp": "2"},
            "cur_power": {"type": "Integer", "set": False, "scale": 1, "unit": "W", "dp": "19"}}),
        dev("c" * 20, "Old bulb", "light", "127.0.0.4", {"switch_led": {**B, "dp": "1"}, "work_mode": {**M, "dp": "2"},
            "bright_value": {**I(25, 255), "dp": "3"}, "colour_data": {**J, "dp": "5"}}),
        dev("e" * 20, "Far lamp", "light", None, {"switch_led": {**B, "dp": "20"}, "work_mode": {**M, "dp": "21"}, "bright_value_v2": {**I(10, 1000), "dp": "22"},
            "temp_value_v2": {**I(0, 1000), "dp": "23"}, "colour_data_v2": {**J, "dp": "24"}, "countdown_1": {**I(0, 86400), "dp": "26"}}),
        dev("d" * 20, "Unplugged", "switch", "127.0.0.9", {"switch_1": {**B, "dp": "1"}})]
os.makedirs(home + "/.config/plasma-smartlife")
bad = 0


def run(*a):
    r = subprocess.run([sys.executable, PROG, *a], env=env, capture_output=True, text=True, timeout=60)
    return r


def check(name, got, want):
    global bad
    ok = got == want; bad += not ok
    print(("ok    " if ok else "WRONG ") + name + ("" if ok else f": got {got!r}, wanted {want!r}"))


def ask(req):
    t = base64.urlsafe_b64encode(json.dumps(req).encode()).decode().rstrip("=")
    open(home + "/.config/plasma-smartlife/request.ini", "w").write("[General]\nrequest=" + t + "\n")
    return {d["name"]: d for d in json.loads(run("do").stdout)["devices"]}


check("before setup", json.loads(run("status").stdout), {"setup": False, "devices": [], "buttons": []})
json.dump(devs, open(home + "/.config/plasma-smartlife/devices.json", "w"))
r = run("status"); d = {x["name"]: x for x in json.loads(r.stdout)["devices"]}
check("no key in what the widget sees", KEY.decode() in r.stdout or "127.0" in r.stdout, False)
check("lamp values", d["Desk lamp"]["values"], {"switch_led": False, "work_mode": "white", "bright_value_v2": 500, "temp_value_v2": 300, "colour_data_v2": "#ff0000"})
check("plug power", d["Twin plug"]["values"]["cur_power"], 123.4)
check("main switch", (d["Desk lamp"]["main"], d["Twin plug"]["main"]), ("switch_led", "switch_1"))
check("unplugged is offline", d["Unplugged"]["online"], False)
check("set by name", (run("set", "desk lamp", "switch_led", "on").returncode, lamp["20"]), (0, True))
r = ask({"a" * 20: {"colour_data_v2": "#00ff00"}, "b" * 20: {"switch_2": True}})
check("two devices at once", (lamp["21"], lamp["24"], plug["2"]), ("colour", "007803e803e8", True))
check("new state comes back", r["Desk lamp"]["values"]["colour_data_v2"], "#00ff00")
ask({"a" * 20: {"bright_value_v2": 500}}); check("brightness of a colour", (lamp["24"], lamp["22"]), ("007803e801f6", 500))
ask({"a" * 20: {"temp_value_v2": 800}}); check("white again", (lamp["21"], lamp["23"]), ("white", 800))
ask({"a" * 20: {"bright_value_v2": 99999}}); check("kept in range", lamp["22"], 1000)
ask({"a" * 20: {"switch_led": "maybe", "nonsense": 1, "work_mode": "disco"}}); check("nonsense ignored", (lamp["20"], lamp["21"]), (True, "white"))
ask({"c" * 20: {"colour_data": "#0000ff"}}); check("older bulb's colours", old["5"], "0000ff00f0ffff")
check("can't set a reading", run("set", "Twin plug", "cur_power", "5").returncode, 1)
check("unknown name", run("set", "Nope", "switch", "on").stderr.strip(), "No device with that name")
check("list hides keys", KEY.decode() in run("list").stdout, False)
C = home + "/.config/plasma-smartlife/"
json.dump({"code": "x", "terminal": "t", "endpoint": "e", "token": {"access_token": "OLD"}}, open(C + "session.json", "w"))
check("get buttons", run("buttons").stdout.split("\n")[:2], ["All Lights", "Hallway Bright"])
far = {"online": True, "status": {"switch_led": True, "work_mode": "white", "bright_value_v2": 400, "temp_value_v2": 0, "colour_data_v2": '{"h":120,"s":1000,"v":500}'}}
json.dump(far, open(home + "/far.json", "w")); now = lambda: json.load(open(home + "/far.json"))["status"]
d = {x["name"]: x for x in json.loads(run("look").stdout)["devices"]}["Far lamp"]
check("a lamp that refuses is read through Tuya", (d["online"], d["via"], d["values"]["switch_led"], d["values"]["colour_data_v2"]), (True, "tuya", True, "#008000"))
n = os.path.getsize(home + "/asked"); run("look"); run("status"); check("Tuya isn't asked every time", os.path.getsize(home + "/asked"), n)
run("refresh"); check("the refresh button does ask", os.path.getsize(home + "/asked"), n + 1)
ask({"e" * 20: {"switch_led": False}}); check("and switched through Tuya", now()["switch_led"], False)
ask({"e" * 20: {"colour_data_v2": "#0000ff"}}); check("its colour", (now()["work_mode"], json.loads(now()["colour_data_v2"])), ("colour", {"h": 240, "s": 1000, "v": 1000}))
ask({"e" * 20: {"bright_value_v2": 500}}); check("brightness of its colour", (json.loads(now()["colour_data_v2"])["v"], now()["bright_value_v2"]), (500, 400))
ask({"e" * 20: {"temp_value_v2": 700}}); check("its white", (now()["work_mode"], now()["temp_value_v2"]), ("white", 700))
ask({"e" * 20: {"countdown_1": 1800, "work_mode": "disco"}}); check("its timer; nonsense ignored", (now()["countdown_1"], now()["work_mode"]), (1800, "white"))
far["online"] = False; json.dump(far, open(home + "/far.json", "w")); os.unlink(C + "cloud.json")
check("off at the wall says so", "off at the wall" in run("set", "far lamp", "switch_led", "on").stderr, True)
r = run("status").stdout
check("widget gets the buttons", json.loads(r)["buttons"], [{"id": "s1", "name": "All Lights", "devices": []}, {"id": "s2", "name": "Hallway Bright", "devices": ["e" * 20]}])
def tap(i):
    t = base64.urlsafe_b64encode(json.dumps({"press": {i: 1}}).encode()).decode().rstrip("=")
    open(C + "request.ini", "w").write("[General]\nrequest=" + t + "\n"); return json.loads(run("tap").stdout)
check("tap", (tap("s2"), open(home + "/pressed").read()), ({"tapped": ["s2"], "error": ""}, "h1s2 "))
check("new token kept, private", (json.load(open(C + "session.json"))["token"]["access_token"], os.stat(C + "session.json").st_mode & 0o777), ("NEWTOKEN", 0o600))
check("press by name", (run("press", "all lights").returncode, open(home + "/pressed").read()), (0, "h1s2 h1s1 "))
check("button gone", "any more" in tap("s9")["error"], True)
open(home + "/offline", "w"); check("offline", "internet" in tap("s1")["error"], True)
os.unlink(home + "/offline"); open(home + "/hang", "w"); env["SMARTLIFE_LIMIT"] = "2"
t0 = __import__("time").time(); code = run("tap").returncode
check("gives up when nothing answers", (code != 0, __import__("time").time() - t0 < 10), (True, True)); os.unlink(home + "/hang"); del env["SMARTLIFE_LIMIT"]
check("no token shown", "TOKEN" in r + run("list").stdout, False)
r = json.loads(run("names").stdout); check("names, no keys", (r["setup"], len(r["buttons"]), KEY.decode() in json.dumps(r)), (True, 2, False))
r = json.loads(run("sync").stdout); check("sync finds new and gone", (r["added"], "Desk lamp" in r["gone"], r["error"]), (["New lamp"], True, ""))
run("signout"); check("sign out", (os.path.exists(C + "session.json"), "Signed out" in tap("s1")["error"]), (False, True))
print("\nall good" if not bad else f"\n{bad} WRONG"); sys.exit(bool(bad))
