#!/usr/bin/env python3
"""Tests for the router-side aw1000ctl backend (run with ucode in PATH)."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CTL = ROOT.parent / "feed/aw1000-custom/files/usr/bin/aw1000ctl"
FIXTURES = ROOT / "fixtures"

UCI_STUB = r"""#!/usr/bin/env python3
import json, os, sys
state_path = os.environ["UCI_STATE"]
log_path = os.environ["UCI_LOG"]
try:
    state = json.load(open(state_path))
except Exception:
    state = {"values": {}, "show": {}}


def save():
    json.dump(state, open(state_path, "w"))


def log(line):
    with open(log_path, "a") as f:
        f.write(line + "\n")


args = [a for a in sys.argv[1:] if a != "-q"]
if not args:
    sys.exit(1)
cmd = args[0]
if cmd == "get":
    key = args[1]
    if key in state["values"]:
        print(state["values"][key])
        sys.exit(0)
    sys.exit(1)
if cmd == "show":
    cfg = args[1]
    text = state["show"].get(cfg, "")
    if text:
        print(text.rstrip())
    sys.exit(0 if text else 1)
if cmd == "set":
    k, v = args[1].split("=", 1)
    state["values"][k] = v
    save()
    log("set " + args[1])
    sys.exit(0)
if cmd == "add_list":
    k, v = args[1].split("=", 1)
    cur = state["values"].get(k, "")
    state["values"][k] = (cur + " " + v).strip()
    save()
    log("add_list " + args[1])
    sys.exit(0)
if cmd == "delete":
    state["values"].pop(args[1], None)
    save()
    log("delete " + args[1])
    sys.exit(0)
if cmd == "commit":
    log("commit " + (args[1] if len(args) > 1 else ""))
    sys.exit(0)
if cmd == "batch":
    for line in sys.stdin.read().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("set "):
            k, v = line[4:].split("=", 1)
            v = v.strip("'")
            state["values"][k] = v
            log("set " + k + "=" + v)
        elif line.startswith("add_list "):
            k, v = line[9:].split("=", 1)
            v = v.strip("'")
            cur = state["values"].get(k, "")
            state["values"][k] = (cur + " " + v).strip()
            log("add_list " + k + "=" + v)
        elif line.startswith("delete "):
            state["values"].pop(line[7:], None)
            log("delete " + line[7:])
        elif line.startswith("commit "):
            log("commit " + line[7:])
    save()
    sys.exit(0)
sys.exit(1)
"""

AT_STUB = r"""#!/usr/bin/env python3
import os, sys
from pathlib import Path
cmd = sys.argv[-1]
with open(os.environ["AT_LOG"], "a") as f:
    f.write(cmd + "\n")
fix = Path(os.environ["AT_FIXTURES"])


def emit(name, default="OK\n"):
    p = fix / name
    if p.exists():
        sys.stdout.write(p.read_text())
        sys.exit(0)
    sys.stdout.write(default)
    sys.exit(0)


if "policy_band" in cmd:
    emit("policy_band")
elif "lte_band" in cmd:
    emit("current_bands")
elif "QENG" in cmd:
    emit("scan")
else:
    emit("other")
"""

IFSTATUS_STUB = """#!/bin/sh
cat <<'JSON'
{"up":true,"uptime":3095,"l3_device":"wwan0","ipv4-address":[{"address":"192.0.2.11"}]}
JSON
"""

UBUS_STUB = r"""#!/bin/sh
echo "$@" >> "$UBUS_LOG"
exit 0
"""

PORTS_STUB = "#!/bin/sh\necho /dev/ttyUSB2\n"


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="aw1000ctl-test-"))
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.ucode = os.environ.get("UCODE") or shutil.which("ucode") or "ucode"
        self.write_exec("uci", UCI_STUB)
        self.write_exec("aw1000-at", AT_STUB)
        self.write_exec("ifstatus", IFSTATUS_STUB)
        self.write_exec("ubus", UBUS_STUB)
        self.write_exec("aw1000-modem-ports", PORTS_STUB)
        self.uci_state = self.tmp / "uci.json"
        self.uci_log = self.tmp / "uci.log"
        self.at_log = self.tmp / "at.log"
        self.ubus_log = self.tmp / "ubus.log"
        self.at_fix = self.tmp / "at"
        self.at_fix.mkdir()
        self.uci_state.write_text(json.dumps({"values": {}, "show": {}}))
        self.uci_log.write_text("")
        self.at_log.write_text("")
        self.ubus_log.write_text("")
        self.env = dict(os.environ)
        self.env.update({
            "PATH": str(self.bin) + ":" + os.environ["PATH"],
            "AW1000_STATUS_DIR": str(FIXTURES / "status"),
            "AW1000_PORTS_BIN": str(self.bin / "aw1000-modem-ports"),
            "AW1000_AT_BIN": str(self.bin / "aw1000-at"),
            "UCI_STATE": str(self.uci_state),
            "UCI_LOG": str(self.uci_log),
            "AT_LOG": str(self.at_log),
            "AT_FIXTURES": str(self.at_fix),
            "UBUS_LOG": str(self.ubus_log),
            "AW1000_SHADOW": str(self.tmp / "shadow"),
        })
        (self.tmp / "shadow").write_text("root:$6$hash:0:0:99999:7:::\n")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def write_exec(self, name, text):
        p = self.bin / name
        p.write_text(text)
        p.chmod(0o755)

    def at_fixture(self, name, text):
        (self.at_fix / name).write_text(text)

    def uci_setup(self, values=None, show=None):
        self.uci_state.write_text(json.dumps({"values": values or {}, "show": show or {}}))

    def run_ctl(self, *args, status_dir=None):
        env = dict(self.env)
        if status_dir:
            env["AW1000_STATUS_DIR"] = str(status_dir)
        p = subprocess.run(
            [self.ucode, str(CTL), *args],
            env=env, text=True, capture_output=True, timeout=20,
        )
        self.assertEqual(p.returncode, 0, p.stderr + p.stdout)
        return json.loads(p.stdout) if p.stdout.strip().startswith("{") else p.stdout.strip()

    def test_status_lte_sa_nsa(self):
        lte = self.run_ctl("status")
        self.assertEqual(lte["mode"], "LTE | B28 (700 MHz) @20 MHz")
        self.assertEqual(lte["operator_name"], "Digi")
        self.assertEqual(lte["registration"], "1")
        self.assertEqual(lte["pci"], 428)
        self.assertEqual(lte["earfcn"], 9310)
        self.assertEqual(lte["rsrp"], -106)
        self.assertEqual(lte["cid_dec"], 180977950)
        self.assertEqual(lte["firmware"], "RG500QEAAAR13A01M4G")
        self.assertEqual(lte["mtemp"], "46 &deg;C")
        self.assertEqual(lte["conn_time"], "0d, 00:51:35")

        sa = self.run_ctl("status", status_dir=FIXTURES / "status_sa")
        self.assertEqual(sa["mode"], "5G SA | n78 (3500 MHz) @100 MHz")
        self.assertEqual(sa["registration"], "1")
        self.assertEqual(sa["cid_dec"], 2594364847)
        self.assertEqual(sa["pband"], "n78 (3500 MHz) @100 MHz")
        self.assertEqual(sa["signal"], 90)

        nsa = self.run_ctl("status", status_dir=FIXTURES / "status_nsa")
        self.assertTrue(nsa["mode"].startswith("5G NSA | B28"))
        self.assertIn("n78 (3500 MHz) @100 MHz", nsa["s1band"])
        self.assertIn("B3 (1800 MHz) @20 MHz", nsa["s2band"])
        self.assertEqual(nsa["pci"], 428)

    def test_band_info(self):
        self.at_fixture("policy_band", (
            '+QNWPREFCFG: "lte_band",1:3:5:7:8:28\n'
            '+QNWPREFCFG: "nsa_nr5g_band",1:3:78\n'
            '+QNWPREFCFG: "nr5g_band",28:78\nOK\n'
        ))
        self.at_fixture("current_bands", (
            '+QNWPREFCFG: "lte_band",3:7:8:28\n'
            '+QNWPREFCFG: "nsa_nr5g_band",1:3:78\n'
            '+QNWPREFCFG: "nr5g_band",28:78\n'
            '+QNWPREFCFG: "mode_pref",LTE\nOK\n'
        ))
        info = self.run_ctl("band-info")
        self.assertEqual([x["band"] for x in info["supported"]], [1, 3, 5, 7, 8, 28])
        self.assertEqual(info["enabled"], [3, 7, 8, 28])
        self.assertEqual(info["enabled5gnsa"], [1, 3, 78])
        self.assertEqual(info["enabled5gsa"], [28, 78])
        self.assertEqual(info["mode_pref"], "LTE")
        self.assertIn("2100", info["supported"][0]["txt"])

    def test_config_lockband_and_pcilock(self):
        self.uci_setup(values={
            "aw1000_custom.settings": "settings",
            "aw1000_custom.settings.mode_pref": "LTE:NR5G",
            "aw1000_modem.lock.lte": "9310,428",
        })
        lb = self.run_ctl("config", "lockband")
        self.assertEqual(lb["mode_pref"], "LTE:NR5G")
        self.assertEqual(lb["set_port"], "/dev/ttyUSB2")
        pc = self.run_ctl("config", "pcilock")
        self.assertEqual(pc["enabled"], "1")
        self.assertEqual(pc["tech"], "lte")
        self.assertEqual((pc["freq"], pc["pci"]), ("9310", "428"))

        self.uci_setup(values={
            "aw1000_custom.settings": "settings",
            "aw1000_custom.settings.mode_pref": "NR5G",
            "aw1000_modem.lock.nr5g_sa": "74,634080,30,78",
        })
        pc = self.run_ctl("config", "pcilock")
        self.assertEqual((pc["tech"], pc["pci"], pc["freq"], pc["scs"], pc["band"]),
                         ("nr", "74", "634080", "30", "78"))

    def test_cell_scan(self):
        self.at_fixture("scan", (
            '+QENG: "servingcell","NOCONN","LTE","FDD",502,16,AC9811E,428,9310,28,5,5,145E,-106,-15,-72,9,6,235,-\n'
            '+QENG: "neighbourcell intra","LTE",9310,428,-15,-106,-72,-,-,-,-,-,-\n'
            '+QCAINFO: "PCC",9310,100,"LTE BAND 28",1,428,-106,-15,-72,0\nOK\n'
        ))
        data = self.run_ctl("cell-scan")
        self.assertTrue(data["ok"])
        self.assertEqual(len(data["serving"]), 1)
        self.assertEqual(len(data["neighbour"]), 1)
        self.assertEqual(data["cainfo"][0]["band"], "LTE BAND 28")
        self.assertEqual(data["cainfo"][0]["pci"], "428")

    def test_set_bands_and_mode(self):
        self.uci_setup(values={"aw1000_custom.settings": "settings"})
        self.assertEqual(self.run_ctl("set-bands", "sa", "78", "28"), "OK")
        self.assertIn('AT+QNWPREFCFG="nr5g_band",28:78', self.at_log.read_text())
        self.assertEqual(self.run_ctl("set-mode", "NR5G:LTE"), "OK")
        self.assertIn('AT+QNWPREFCFG="mode_pref",LTE:NR5G', self.at_log.read_text())
        self.assertIn("aw1000_custom.settings.mode_pref=LTE:NR5G", self.uci_log.read_text())

    def test_cell_lock_unlock(self):
        self.uci_setup(values={"aw1000_modem.lock": "lock"})
        res = self.run_ctl("cell-lock", "nr", "634080", "74", "30", "78")
        self.assertTrue(res["ok"])
        log = self.at_log.read_text()
        self.assertIn('AT+QNWLOCK="common/4g",0', log)
        self.assertIn('AT+QNWLOCK="common/5g",74,634080,30,78', log)
        pc = self.run_ctl("config", "pcilock")
        self.assertEqual(pc["enabled"], "1")
        self.assertEqual(pc["tech"], "nr")
        res = self.run_ctl("cell-unlock")
        self.assertTrue(res["ok"])
        pc = self.run_ctl("config", "pcilock")
        self.assertEqual(pc["enabled"], "0")
        self.assertIn('AT+QNWLOCK="common/5g",0', self.at_log.read_text())

    def test_uci_defaults(self):
        script = ROOT.parent / "feed/aw1000-custom/files/etc/uci-defaults/999-zz-aw1000-custom"
        self.uci_setup(values={}, show={
            "firewall": "firewall.@zone[1].name='wan'\n",
            "bcp38": "bcp38.cfg018e45=bcp38\n",
            "wireless": "wireless.default_radio0=wifi-iface\n",
        })
        env = dict(self.env)
        env["PATH"] = str(self.bin) + ":" + os.environ["PATH"]
        subprocess.run(["sh", str(script)], env=env, check=True)
        log = self.uci_log.read_text()
        self.assertIn("set firewall.@zone[1].input=DROP", log)
        self.assertIn("set firewall.@zone[1].forward=REJECT", log)
        self.assertIn("set firewall.@defaults[0].drop_invalid=1", log)
        self.assertIn("set bcp38.cfg018e45.interface=wwan0_1", log)
        self.assertIn("delete wireless.default_radio0.wps_pushbutton", log)
        self.assertIn("set footstrap.settings.palette=hicontrast", log)
        self.assertIn("set footstrap.settings.accent=#21c7a8", log)
        self.assertIn("set system.@system[0].aw1000_custom=1", log)
        # A second run is a no-op once the marker is set.
        self.uci_log.write_text("")
        subprocess.run(["sh", str(script)], env=env, check=True)
        self.assertEqual(self.uci_log.read_text(), "")

    def test_health(self):
        self.uci_setup(show={
            "firewall": (
                "firewall.@defaults[0]=defaults\n"
                "firewall.@defaults[0].synflood_protect='1'\n"
                "firewall.@defaults[0].drop_invalid='1'\n"
                "firewall.@zone[1]=zone\n"
                "firewall.@zone[1].name='wan'\n"
                "firewall.@zone[1].input='DROP'\n"
                "firewall.@zone[1].forward='REJECT'\n"
            ),
            "wireless": (
                "wireless.radio0=wifi-device\n"
                "wireless.default_radio0=wifi-iface\n"
                "wireless.default_radio0.wps_pushbutton='0'\n"
            ),
            "bcp38": "bcp38.@bcp38[0]=bcp38\nbcp38.@bcp38[0].enabled='1'\nbcp38.@bcp38[0].interface='wwan0_1'\n",
        })
        h = self.run_ctl("health", status_dir=FIXTURES / "status_sa")
        self.assertTrue(h["security_ok"], h["security"])
        self.assertEqual(h["temperatures"]["cpu"], 61)
        self.assertEqual(h["temperatures"]["modem"], 45)
        self.assertEqual(h["modem"]["mtemp"], 52)
        checks = {c["id"]: c["ok"] for c in h["security"]}
        self.assertTrue(all(checks.values()))

        self.uci_setup(show={
            "firewall": "firewall.@zone[1]=zone\nfirewall.@zone[1].name='wan'\nfirewall.@zone[1].input='ACCEPT'\n",
            "wireless": "wireless.x=wifi-iface\nwireless.x.wps_pushbutton='1'\n",
            "bcp38": "bcp38.@bcp38[0]=bcp38\nbcp38.@bcp38[0].enabled='0'\n",
        })
        h = self.run_ctl("health")
        self.assertFalse(h["security_ok"])
        checks = {c["id"]: c["ok"] for c in h["security"]}
        self.assertFalse(checks["wan_input"])
        self.assertFalse(checks["wps"])
        self.assertFalse(checks["bcp38"])


if __name__ == "__main__":
    unittest.main()
