#!/usr/bin/env python3
# X-Seti - Dec 2026 - SmartLife Controller: finds, reads and switches Tuya / Smart Life devices
#this belongs in contents/code/smartlife.py - Version: 7
"""
Runs your Tap-to-Run buttons, and controls WiFi lights, switches and plugs over the home network.

  smartlife setup               once (again after adding a device): gets your buttons and devices from the
                                Smart Life app (type your User Code, scan a QR code)
  smartlife buttons             gets your Tap-to-Run buttons again, after changing them in the app
  smartlife sync                gets new devices and buttons, and drops ones you've removed in the app (no QR code)
  smartlife names               the names of everything, as JSON, asking no device (the settings page uses this)
  smartlife press NAME          presses one:  smartlife press "All Lights"
  smartlife signout             ends the sign-in and removes it from this computer
  smartlife find                looks again for devices that have moved to a new address
  smartlife list                your devices and what each can do
  smartlife status              the state of every device, as JSON (the widget uses this)
  smartlife look                the same, asking Tuya afresh about devices this computer can't reach itself
  smartlife refresh             the same, asking Tuya this moment
  smartlife set NAME CODE VALUE changes one thing:  smartlife set "Desk lamp" switch_led on
  smartlife do                  carries out what the widget has asked for (from its request file)
  smartlife tap                 presses the button the widget has asked for (from its request file)

The sign-in is the one Home Assistant uses: Tuya's own device-sharing package with Home Assistant's
public app registration. No password is typed here.

Devices are switched directly, with no internet, where they answer this computer; the rest (hub devices, and
lamps that refuse) go through Tuya, as from the phone. Tap-to-Run buttons live in Tuya's cloud and run
there, as they do from the phone, so the sign-in has to be kept: it's in session.json, next to
devices.json (ids, keys, addresses) in ~/.config/plasma-smartlife, readable by you alone and never
printed. 'smartlife signout' removes it.
Needs: tinytuya (devices), tuya-device-sharing-sdk (buttons, setup), qrcode (setup).
"""
##Methods list -
# die, write, save, load, one_at_a_time, find_hosts, connect, raw_status, from_hex, to_hex, controls_of,
# kind_of, describe, tidy, state, cloud_ask, cloud_state, cloud_change, change, change_any, to_value, tuya, sign_in,
# get_buttons, get_devices, locate, setup, sync, names, status, wanted, do_requests, press, tap, sign_out, show_list, set_one, main
import base64, colorsys, concurrent.futures, contextlib, fcntl, ipaddress, json, os, re, signal, socket, sys, time

HOME = os.path.expanduser("~/.config/plasma-smartlife/")
CONF, BUTTONS, SESSION = HOME + "devices.json", HOME + "buttons.json", HOME + "session.json"
CLOUD = HOME + "cloud.json"        # what Tuya last said about devices that can't be reached directly
RUN = os.environ.get("XDG_RUNTIME_DIR") or os.path.expanduser("~/.cache")
REQUEST = HOME + "request.ini"     # written by the widget
CLIENT, SCHEMA = "HA_3y9q4ak7g4ephrvke", "haauthorize"      # Home Assistant's public registration
PORT = int(os.environ.get("SMARTLIFE_PORT", 6668))
KINDS = {"light": "dj dd fwd xdd dc tgq tgkg gyd fsd tyndj", "switch": "kg tdq wxkg", "plug": "cz pc",
         "sensor": "wsdcg ldcg mcs pir ywbj sj hjjcy", "curtain": "cl clkg", "heating": "wk wkf qn kt"}
MAIN = ("switch_led", "led_switch", "switch", "switch_1")
BRIGHT = ("bright_value", "bright_value_v2", "bright_value_1")


def die(msg): #vers 1
    print(msg, file=sys.stderr)
    sys.exit(1)


def write(path, data): #vers 1
    os.makedirs(HOME, mode=0o700, exist_ok=True)
    tmp = f"{path}.{os.getpid()}"
    with os.fdopen(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
        json.dump(data, f, indent=1)
    os.replace(tmp, path)


def save(devs): #vers 2
    write(CONF, devs)


def load(quiet=False, path=CONF): #vers 2
    try:
        with open(path) as f: return json.load(f)
    except (OSError, ValueError):
        if quiet: return None
        die("Not set up yet: run this with 'setup'")


@contextlib.contextmanager
def one_at_a_time(name): #vers 1
    """Most devices answer only one caller at a time, so take turns."""
    with open(os.path.join(RUN, "smartlife-" + re.sub(r"\W", "", name) + ".lock"), "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


# ---- talking to a device ------------------------------------------------------------------------

def find_hosts(): #vers 1
    """Addresses on this home network that answer on Tuya's port."""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("192.0.2.1", 9))             # sends nothing: just picks the network card
        me = s.getsockname()[0]
    except OSError: return []
    finally: s.close()
    if not ipaddress.ip_address(me).is_private: return []
    def try_one(ip):
        try:
            with socket.create_connection((ip, PORT), timeout=1.2): return ip
        except OSError: return None
    ips = [str(i) for i in ipaddress.ip_network(me + "/24", strict=False).hosts() if str(i) != me]
    with concurrent.futures.ThreadPoolExecutor(64) as ex:
        return [i for i in ex.map(try_one, ips) if i]


def connect(d, ip=None, version=None): #vers 1
    import tinytuya
    t = tinytuya.Device(d["id"], ip or d["ip"], d["key"], version=version or d.get("version") or 3.3,
                        connection_timeout=3, port=PORT)
    t.set_socketRetryLimit(1)
    return t


def raw_status(d, ip=None, version=None): #vers 1
    t = connect(d, ip, version)
    try: r = t.status() or {}
    except Exception: r = {}
    finally: t.close()
    return r.get("dps") or None


def from_hex(h): #vers 1
    """A device's colour as #rrggbb. Newer ones: hhhhssssvvvv, older ones: rrggbb0hhhssvv."""
    try:
        if len(h) == 12:
            r, g, b = colorsys.hsv_to_rgb(int(h[:4], 16) / 360, int(h[4:8], 16) / 1000, int(h[8:], 16) / 1000)
            return "#%02x%02x%02x" % tuple(round(x * 255) for x in (r, g, b))
        if len(h) == 14: return "#" + h[:6].lower()
    except (TypeError, ValueError): pass
    return None


def to_hex(rgb, old): #vers 1
    r, g, b = (int(rgb[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if len(old or "") == 14:
        return "%s%04x%02x%02x" % (rgb[1:].lower(), round(h * 360), round(s * 255), round(v * 255))
    return "%04x%04x%04x" % (round(h * 360), round(s * 1000), round(v * 1000))


# ---- what a device can do -----------------------------------------------------------------------

def controls_of(d): #vers 1
    """What the app says this device has: {code: {dp, type, min, max, ...}}"""
    dp = {s["status_code"]: str(n) for n, s in (d.local_strategy or {}).items() if s.get("status_code")}
    out = {}
    for src, can_set in ((d.status_range or {}, False), (d.function or {}, True)):
        for code, f in src.items():
            try: v = json.loads(f.values or "{}")
            except (ValueError, TypeError): v = {}
            if not isinstance(v, dict): v = {}
            c = {"dp": dp.get(code), "type": f.type, "set": can_set}
            c.update({k: v[k] for k in ("min", "max", "step", "scale", "unit", "range") if k in v})
            out[code] = c
    return out


def kind_of(category, controls): #vers 1
    for k, cats in KINDS.items():
        if category in cats.split(): return k
    if any(c in controls for c in BRIGHT + ("switch_led",)): return "light"
    return "switch" if any(c.startswith("switch") for c in controls) else "other"


def describe(d): #vers 1
    c = controls_of(d)
    return {"id": d.id, "name": d.name, "key": d.local_key, "kind": kind_of(d.category, c),
            "product": d.product_name, "hub": bool(getattr(d, "sub", False)), "controls": c}


def tidy(c, raw): #vers 1
    """A device's raw number as something to show."""
    if isinstance(raw, str) and raw.startswith("{") and '"h"' in raw:       # a colour, as Tuya's cloud gives it
        try: raw = json.loads(raw)
        except ValueError: return None
    if isinstance(raw, dict):
        if not {"h", "s", "v"} <= raw.keys(): return None
        top = 255 if max(raw["s"], raw["v"]) <= 255 and not c.get("v2") else 1000
        return "#%02x%02x%02x" % tuple(round(x * 255) for x in colorsys.hsv_to_rgb(raw["h"] / 360, min(1, raw["s"] / top), min(1, raw["v"] / top)))
    if c["type"] == "Json" or (isinstance(raw, str) and re.fullmatch(r"[0-9a-fA-F]{12}|[0-9a-fA-F]{14}", raw)):
        return from_hex(raw)
    if type(raw) is int and c.get("scale") and not c.get("set"): return round(raw / 10 ** int(c["scale"]), 2)
    return raw


def state(d, dps, cloud=None): #vers 2
    """One device for the widget: no key, no address. From the device's own answer, or from Tuya's."""
    c = d["controls"]
    if dps: vals = {k: tidy(x, dps[x["dp"]]) for k, x in c.items() if x.get("dp") in dps}
    else: vals = {k: tidy({**x, "v2": k.endswith("_v2")}, cloud["status"][k]) for k, x in c.items() if cloud and k in cloud["status"]}
    online = bool(dps) or bool(cloud and cloud["online"])
    main = next((k for k in MAIN if k in c), next((k for k in c if k.startswith("switch") and c[k]["type"] == "Boolean"), ""))
    return {"id": d["id"], "name": d["name"], "kind": d["kind"], "online": online, "via": "direct" if dps else "tuya" if online else "", "known": bool(dps or cloud), "hub": d.get("hub", False),
            "main": main, "values": vals,
            "controls": {k: {n: v for n, v in x.items() if n != "dp"} for k, x in c.items() if x.get("dp") or cloud}}


def change(d, wants): #vers 1
    """Set things on one device: {code: value}. Gives back its new state."""
    c = d["controls"]
    with one_at_a_time(d["id"]):
        t = connect(d)
        try:
            now = (t.status() or {}).get("dps") or {}
            if not now: return state(d, None)
            dp = lambda k: c[k]["dp"]
            colour = next((k for k in c if k.startswith("colour_data") and c[k].get("dp")), None)
            mode = c.get("work_mode", {}).get("dp")
            send = {}
            for code, v in wants.items():
                x = c.get(code)
                if not x or not x.get("dp") or not x.get("set"): continue
                if x["type"] == "Boolean":
                    if type(v) is not bool: continue
                elif x["type"] == "Integer":
                    if type(v) not in (int, float): continue
                    v = int(min(max(round(v), x.get("min", 0)), x.get("max", 1000)))
                    if mode and code in BRIGHT and now.get(mode) == "colour" and colour:
                        # in a colour, brightness is part of the colour itself
                        rgb = from_hex(now.get(dp(colour), "")) or "#ffffff"
                        h, s, _ = colorsys.rgb_to_hsv(*(int(rgb[i:i + 2], 16) / 255 for i in (1, 3, 5)))
                        rgb = "#%02x%02x%02x" % tuple(round(p * 255) for p in colorsys.hsv_to_rgb(h, s, v / x.get("max", 1000)))
                        send[dp(colour)] = to_hex(rgb, now.get(dp(colour)))
                        continue
                    if mode and code.startswith("temp_value"): send[mode] = "white"
                elif x["type"] == "Enum":
                    if v not in x.get("range", []): continue
                elif code == colour:
                    if not re.fullmatch(r"#[0-9a-fA-F]{6}", str(v)): continue
                    v = to_hex(v, now.get(x["dp"]))
                    if mode: send[mode] = "colour"
                else: continue
                send[x["dp"]] = v
            if send:
                t.set_multiple_values(send)
                now = {**now, **((t.status() or {}).get("dps") or send)}
            return state(d, now)
        except Exception: return state(d, None)
        finally: t.close()


def why(e): #vers 1
    """What went wrong with Tuya, in words."""
    what = getattr(e, "error_message", "") or type(e).__name__
    return "No answer from Tuya: is the internet on?" if "Connection" in what or "Timeout" in what else "Tuya said: " + str(what)


def cloud_ask(devs, age): #vers 1
    """What Tuya says about these devices: {id: {online, status}}. One request for all; kept, and asked again after `age` seconds."""
    kept = load(True, CLOUD) or {"t": 0, "devices": {}}
    s = load(True, SESSION)
    if not devs or not s or (time.time() - kept["t"] < age and all(d["id"] in kept["devices"] for d in devs)): return kept["devices"]
    try:
        with one_at_a_time("session"):
            m = tuya(load(path=SESSION))
            homes = kept.get("homes") or [h.id for h in m.home_repository.query_homes()]
            # by home: asked for by device, Tuya calls every one of them online, even with the power off
            got = [x for h in homes for x in m.customer_api.get("/v1.0/m/life/ha/home/devices", {"homeId": h})["result"]]
        new = {d["id"]: {"online": False, "status": {}} for d in devs}
        new.update({x["id"]: {"online": bool(x.get("online")), "status": {i["code"]: i["value"] for i in x.get("status") or [] if "code" in i and "value" in i}} for x in got})
        write(CLOUD, {"t": time.time(), "homes": homes, "devices": {**kept["devices"], **new}})
        return {**kept["devices"], **new}
    except Exception:
        # don't ask again at once, and don't claim to know
        write(CLOUD, {**kept, "t": time.time() - max(0, age - 30)})
        return {i: {**x, "online": False} for i, x in kept["devices"].items()} if time.time() - kept["t"] > 900 else kept["devices"]


def cloud_change(d, wants): #vers 1
    """Set things on one device through Tuya: {code: value}. Gives back its new state, or raises."""
    c, known = d["controls"], cloud_ask([d], 5).get(d["id"]) or {"online": True, "status": {}}
    now, send = dict(known["status"]), {}
    colour = next((k for k in c if k.startswith("colour_data")), None)
    def hsv(rgb):
        h, s, v = colorsys.rgb_to_hsv(*(int(rgb[i:i + 2], 16) / 255 for i in (1, 3, 5)))
        top = 1000 if colour.endswith("_v2") else 255
        return {"h": round(h * 360), "s": round(s * top), "v": round(v * top)}
    for code, v in wants.items():
        x = c.get(code)
        if not x or not x.get("set"): continue
        if x["type"] == "Boolean":
            if type(v) is not bool: continue
        elif x["type"] == "Integer":
            if type(v) not in (int, float): continue
            v = int(min(max(round(v), x.get("min", 0)), x.get("max", 1000)))
            if code in BRIGHT and now.get("work_mode") == "colour" and colour:
                rgb = tidy({"type": "Json", "v2": colour.endswith("_v2")}, now.get(colour) or {"h": 0, "s": 0, "v": 0}) or "#ffffff"
                send[colour] = {**hsv(rgb), "v": round((1000 if colour.endswith("_v2") else 255) * v / x.get("max", 1000))}
                continue
            if code.startswith("temp_value") and "work_mode" in c: send["work_mode"] = "white"
        elif x["type"] == "Enum":
            if v not in x.get("range", []): continue
        elif code == colour:
            if not re.fullmatch(r"#[0-9a-fA-F]{6}", str(v)): continue
            v = hsv(v)
            if "work_mode" in c: send["work_mode"] = "colour"
        else: continue
        send[code] = v
    if send:
        with one_at_a_time("session"):
            tuya(load(path=SESSION)).send_commands(d["id"], [{"code": k, "value": v} for k, v in send.items()])
        now.update(send)
        kept = load(True, CLOUD) or {"t": 0, "devices": {}}
        kept["devices"][d["id"]] = {"online": known["online"], "status": now}
        write(CLOUD, kept)
    return state(d, None, {"online": known["online"], "status": now})


def change_any(d, wants): #vers 1
    """Straight to the device if it answers, otherwise through Tuya. Gives back its state and what went wrong, or ''."""
    r = change(d, wants) if d.get("ip") and not d["hub"] else None
    if r and r["online"]: return r, ""
    if not load(True, SESSION): return state(d, None), d["name"] + " didn't answer"
    try: r = cloud_change(d, wants)
    except Exception as e: return state(d, None), why(e)
    return r, "" if r["online"] else d["name"] + " is off at the wall, or has lost its WiFi"


def to_value(text): #vers 1
    low = text.lower()
    if low in ("on", "true", "yes"): return True
    if low in ("off", "false", "no"): return False
    return int(text) if re.fullmatch(r"-?\d+", text) else text


# ---- setting up ---------------------------------------------------------------------------------

def tuya(s): #vers 1
    """The Tuya account, from the kept sign-in. Tuya changes the tokens now and then: keep the new ones."""
    from tuya_sharing import Manager, SharingTokenListener
    class Keep(SharingTokenListener):
        def update_token(self, token_info):
            s["token"] = token_info
            write(SESSION, s)
    return Manager(CLIENT, s["code"], s["terminal"], s["endpoint"], s["token"], Keep())


def sign_in(): #vers 2
    from tuya_sharing import LoginControl
    import qrcode
    print("In the Smart Life app: Me > the cog (top right) > Account and Security > User Code\n")
    code = input("Your User Code: ").strip()
    if not re.fullmatch(r"[A-Za-z0-9]{4,20}", code): die("That doesn't look like a User Code")
    login = LoginControl()
    r = login.qr_code(CLIENT, SCHEMA, code)
    if not r.get("success"): die("Tuya said no: " + str(r.get("msg", "unknown reason")))
    token = r["result"]["qrcode"]
    q = qrcode.QRCode(border=2)
    q.add_data("tuyaSmart--qrLogin?token=" + token)
    q.print_ascii(invert=True)
    print("Scan this with the Smart Life app's own scanner (Home, + at the top right, Scan) and confirm.")
    print("Waiting", end="", flush=True)
    for _ in range(60):
        time.sleep(3); print(".", end="", flush=True)
        ok, info = login.login_result(token, CLIENT, code)
        if ok: break
    else: die("\nNobody confirmed in 3 minutes - run setup again for a new code")
    print(" signed in")
    keep = {k: info.get(k) for k in ("t", "uid", "expire_time", "access_token", "refresh_token")}
    s = {"code": code, "terminal": info["terminal_id"], "endpoint": info["endpoint"], "token": keep}
    write(SESSION, s)
    return tuya(s)


def get_buttons(m): #vers 2
    homes = [h.id for h in m.home_repository.query_homes()]
    # keep the order they come in: it's the app's
    b = [{"id": str(x.scene_id), "home": str(x.home_id), "name": x.name.strip().strip('"'),
          "devices": sorted({a["entity_id"] for a in x.actions or [] if a.get("entity_id")})}      # what it switches
         for x in m.scene_repository.query_scenes(homes) if x.enabled]
    write(BUTTONS, b)
    return b


def get_devices(m): #vers 1
    """The account's devices, keeping the addresses already known."""
    m.update_device_cache()
    found = [describe(d) for d in m.device_map.values()]
    old = {d["id"]: d for d in load(quiet=True) or []}
    for d in found:
        was = old.get(d["id"], {})
        if was.get("ip"): d.update(ip=was["ip"], version=was.get("version"))
    save(found)
    return found


def locate(devs): #vers 1
    """Fill in the address of every device that doesn't answer. True if anything changed."""
    lost = [d for d in devs if not d["hub"] and not (d.get("ip") and raw_status(d))]
    if not lost: return False
    changed = False
    # 1. the devices announce themselves every few seconds
    try:
        import tinytuya
        heard = {x.get("gwId"): x for x in (tinytuya.deviceScan(False, 10, False, False) or {}).values()}
    except Exception: heard = {}
    for d in lost:
        x = heard.get(d["id"])
        if x and x.get("ip"):
            d.update(ip=x["ip"], version=float(x.get("version") or 3.3)); changed = True
    # 2. a firewall can block those announcements: try the rest against every address that answers
    lost = [d for d in lost if d["id"] not in heard]
    used = {d.get("ip") for d in devs if d not in lost}
    for ip in (find_hosts() if lost else []):
        if ip in used: continue
        for d, v in [(d, v) for d in lost for v in (3.3, 3.4, 3.5)]:
            if raw_status(d, ip, v):
                d.update(ip=ip, version=v); lost.remove(d); changed = True
                break
    return changed


def setup(): #vers 3
    m = sign_in()
    b = get_buttons(m)
    print(f"\n{len(b)} Tap-to-Run button(s): " + ", ".join(x["name"] for x in b))
    found = get_devices(m)
    print(f"\n{len(found)} device(s) saved. Looking for them on your network (up to a minute)...")
    if locate(found): save(found)
    show_list(found)
    print("\nSetup is finished: open the widget.")


def sync(): #vers 1
    """Get what's new from the account with the kept sign-in. Says what changed, for the settings page."""
    before = {x["id"]: x["name"] for x in (load(True) or []) + (load(True, BUTTONS) or [])}
    out = {"added": [], "gone": [], "error": ""}
    s = load(True, SESSION)
    if not s: out["error"] = "Signed out: run the setup again"
    else:
        try:
            with one_at_a_time("session"):
                m = tuya(s)
                b, found = get_buttons(m), get_devices(m)
            if locate(found): save(found)
            now = {x["id"]: x["name"] for x in found + b}
            out["added"] = [n for i, n in now.items() if i not in before]
            out["gone"] = [n for i, n in before.items() if i not in now]
        except Exception as e: out["error"] = why(e)
    print(json.dumps(out))


def names(): #vers 1
    devs = load(quiet=True)
    print(json.dumps({"setup": devs is not None, "buttons": [{"id": b["id"], "name": b["name"]} for b in load(True, BUTTONS) or []],
                      "devices": [{"id": d["id"], "name": d["name"], "kind": d["kind"], "hub": d["hub"], "found": bool(d.get("ip"))} for d in devs or []]}))


# ---- commands -----------------------------------------------------------------------------------

def status(age=600): #vers 3
    devs = load(quiet=True)
    if devs is None: print(json.dumps({"setup": False, "devices": [], "buttons": []})); return
    names = [{"id": b["id"], "name": b["name"], "devices": b.get("devices", [])} for b in load(True, BUTTONS) or []]
    def one(d):
        if d["hub"] or not d.get("ip"): return state(d, None)
        with one_at_a_time(d["id"]): return state(d, raw_status(d))
    with concurrent.futures.ThreadPoolExecutor(16) as ex: got = list(ex.map(one, devs))
    # the ones that didn't answer: what does Tuya say?
    far = [d for d, r in zip(devs, got) if not r["online"]]
    said = cloud_ask(far, age)
    got = [r if r["online"] or r["id"] not in said else state(d, None, said[r["id"]]) for d, r in zip(devs, got)]
    print(json.dumps({"setup": True, "t": int(time.time()), "buttons": names, "devices": got}))


def wanted(): #vers 1
    """The widget's request: {device id: {code: value}}"""
    try:
        with open(REQUEST) as f: m = re.search(r'^request="?([\w-]*)', f.read(), re.M)
        text = m.group(1)
        r = json.loads(base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)))
        return {k: v for k, v in r.items() if isinstance(v, dict)}
    except (OSError, ValueError, AttributeError): return {}


def do_requests(): #vers 2
    want = wanted()
    devs = [d for d in load() if d["id"] in want]
    with concurrent.futures.ThreadPoolExecutor(16) as ex: got = list(ex.map(lambda d: change_any(d, want[d["id"]]), devs))
    print(json.dumps({"setup": True, "part": True, "devices": [r for r, _ in got], "error": "; ".join(dict.fromkeys(e for _, e in got if e))}))


def press(ids): #vers 1
    """Run Tap-to-Runs. Gives back what went wrong, or nothing."""
    b = [x for x in load(True, BUTTONS) or [] if x["id"] in ids]
    if not b: return "That button isn't in your Smart Life app any more"
    with one_at_a_time("session"):
        s = load(True, SESSION)
        if not s: return "Signed out: run the setup again"
        try:
            m = tuya(s)
            for x in b: m.trigger_scene(x["home"], x["id"])
        except Exception as e: return why(e)
    return ""


def tap(): #vers 1
    ids = list(wanted().get("press", {}))
    print(json.dumps({"tapped": ids, "error": press(ids)}))


def sign_out(): #vers 1
    s = load(True, SESSION)
    if not s: die("Not signed in")
    try: tuya(s).user_repository.unload(s["terminal"])
    except Exception: print("Tuya didn't answer, so only this computer's copy was removed")
    os.unlink(SESSION)
    if os.path.exists(CLOUD): os.unlink(CLOUD)
    print("Signed out. The buttons stop working here; devices on your network still do.")


def show_list(devs): #vers 1
    for d in devs:
        where = "through a hub, so through Tuya" if d["hub"] else \
                ("on the network" if d.get("ip") else "not reached directly, so through Tuya")
        print(f"\n{d['name']} ({d['kind']}, {d['product']}) - {where}")
        for k, c in d["controls"].items():
            more = f" {c['min']}-{c['max']}" if "min" in c and "max" in c else ""
            print(f"    {k}: {c['type']}{more}" + ("" if c["set"] else ", read only") + ("" if c.get("dp") else ", through Tuya only"))


def set_one(name, code, value): #vers 2
    hit = [d for d in load() if name.lower() == d["name"].lower() or name == d["id"]]
    if len(hit) != 1: die("No device with that name" if not hit else "More than one device has that name")
    if not hit[0]["controls"].get(code, {}).get("set"): die("It can't do that - see 'list'")
    r, bad = change_any(hit[0], {code: to_value(value)})
    if bad: die(bad)
    print(json.dumps(r["values"]))


def main(a): #vers 2
    cmd = a[0] if a else ""
    # the widget waits for these: stop rather than hang if something never answers
    if cmd in ("status", "look", "refresh", "do", "tap", "sync"): signal.alarm(int(os.environ.get("SMARTLIFE_LIMIT", 120 if cmd == "sync" else 40)))
    if cmd == "setup":
        try: setup()
        except (KeyboardInterrupt, EOFError): die("\nStopped")
    elif cmd == "find":
        devs = load()
        if locate(devs): save(devs)
        print(json.dumps({"found": sum(bool(d.get("ip")) for d in devs), "of": len(devs)}))
    elif cmd == "list": show_list(load())
    elif cmd == "status": status()
    elif cmd == "look": status(15)
    elif cmd == "refresh": status(0)
    elif cmd == "do": do_requests()
    elif cmd == "tap": tap()
    elif cmd == "sync": sync()
    elif cmd == "names": names()
    elif cmd == "signout": sign_out()
    elif cmd == "buttons":
        with one_at_a_time("session"): b = get_buttons(tuya(load(path=SESSION)))
        print("\n".join(x["name"] for x in b))
    elif cmd == "press" and len(a) == 2:
        hit = [x["id"] for x in load(path=BUTTONS) if x["name"].lower() == a[1].lower()]
        bad = press(hit) if hit else "No button with that name"
        if bad: die(bad)
    elif cmd == "set" and len(a) == 4: set_one(*a[1:])
    else: print(__doc__)


if __name__ == "__main__": main(sys.argv[1:])
