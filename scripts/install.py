#!/usr/bin/env python3
"""Install Eclipse Native from the checkout with Xcode's command-line tools."""
import argparse
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess as sp
import sys

ROOT = Path(__file__).resolve().parents[1]
APP = "EclipseNative"
TEAM_RE = re.compile(r"[A-Z0-9]{10}")


class SetupError(Exception):
    pass


def run(args, *, timeout=45, stdin=None, optional=False):
    result = sp.run(args, input=stdin, text=True, capture_output=True, timeout=timeout)
    if result.returncode:
        if optional:
            return ""
        detail = (result.stderr or result.stdout).strip().splitlines()
        raise SetupError("\n".join(detail[-8:]) or f"{args[0]} failed.")
    return result.stdout


def signing_teams():
    """Read the OU only from certificates paired with a valid signing identity."""
    identities = run(["security", "find-identity", "-v", "-p", "codesigning"], optional=True)
    valid = set(re.findall(r'([A-F0-9]{40}) "Apple Development:', identities.upper(), re.I))
    if not valid:
        return []
    certs = run(["security", "find-certificate", "-a", "-c", "Apple Development", "-p"], optional=True)
    teams = set()
    for pem in re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", certs, re.S):
        details = run(["openssl", "x509", "-subject", "-noout", "-nameopt", "RFC2253",
                       "-fingerprint", "-sha1"], stdin=pem + "\n", optional=True)
        digest = re.search(r"Fingerprint=([A-Fa-f0-9:]+)", details, re.I)
        team = re.search(r"(?:^|,)OU=([A-Z0-9]{10})(?:,|$)", details, re.M)
        if team and digest and digest[1].replace(":", "").upper() in valid:
            teams.add(team[1])
    return sorted(teams)


def choose_team(explicit):
    if explicit:
        if not TEAM_RE.fullmatch(explicit):
            raise SetupError("Use a 10-character Apple Team ID with --team.")
        return explicit
    teams = signing_teams()
    if len(teams) == 1:
        return teams[0]
    if teams:
        raise SetupError("Multiple signing teams. Pick one with --team TEAM_ID in Terminal.")
    raise SetupError("In Xcode > Settings > Accounts, sign in and create an Apple Development "
                     "certificate, or specify your team with --team TEAM_ID.")


def physical_watches(devices):
    watches = []
    for d in devices:
        hw, conn = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
        if (hw.get("deviceType") == "appleWatch" and hw.get("reality") == "physical"
                and conn.get("pairingState") == "paired" and hw.get("udid")):
            watches.append((hw["udid"], d.get("deviceProperties", {}).get("name", "Apple Watch")))
    return watches


def destinations(simulator):
    if simulator:
        data = json.loads(run(["xcrun", "simctl", "list", "devices", "available", "-j"]))
        return [(d["udid"], d["name"]) for os_id, group in data["devices"].items()
                if "watchOS" in os_id for d in group if d.get("isAvailable", True)]
    data = json.loads(run(["xcrun", "devicectl", "list", "devices", "--timeout", "20",
                           "--json-output", "-"]))
    return physical_watches(data["result"]["devices"])


def select(watches, name, simulator):
    if name:
        matches = [w for w in watches if name in w]
    elif simulator:
        matches = [w for w in watches if "46mm" in w[1].replace(" ", "")]
        if not matches:
            matches = watches
    else:
        matches = watches
    if len(matches) == 1:
        return matches[0][0]
    if len(matches) > 1:
        raise SetupError("Multiple watches match. Run again with --device NAME_OR_UDID. "
                         "Use xcrun " + ("simctl list devices available" if simulator else
                         "devicectl list devices") + " to see local choices.")
    if name:
        raise SetupError("No matching destination. Check --device and the selected device type.")
    if simulator:
        raise SetupError("Create a watchOS simulator in Xcode first. Choose 46 mm for the full layout.")
    raise SetupError("No paired physical Apple Watch. Pair the watch for development in Xcode first.")


def build(work, destination, simulator, team, bundle):
    work.mkdir(parents=True, exist_ok=True)
    log = work / "build.log"
    args = ["xcodebuild", "-project", APP + ".xcodeproj", "-scheme", APP,
            "-configuration", "Debug", "-destination", destination, "-destination-timeout", "90",
            "-derivedDataPath", str(work / "DerivedData")]
    if not simulator:
        args += ["-allowProvisioningUpdates", "-allowProvisioningDeviceRegistration",
                 "DEVELOPMENT_TEAM=" + team, "PRODUCT_BUNDLE_IDENTIFIER=" + bundle]
    print("Building for " + ("watchOS Simulator" if simulator else "Apple Watch") + "…", flush=True)
    with log.open("w") as output:
        result = sp.run(args + ["build"], stdout=output, stderr=sp.STDOUT, timeout=900)
    if result.returncode:
        lines = log.read_text(errors="replace").splitlines()
        errors = [line for line in lines if "error:" in line or "CodeSign failed" in line]
        raise SetupError("\n".join((errors or lines)[-6:]) + f"\nBuild log: {log}")
    sdk = "watchsimulator" if simulator else "watchos"
    app = work / "DerivedData/Build/Products" / ("Debug-" + sdk) / (APP + ".app")
    with (app / "Info.plist").open("rb") as f:
        info = plistlib.load(f)
    if info["CFBundleExecutable"] != APP or not info.get("WKWatchOnly"):
        raise SetupError("Unexpected build product. Stopped before installation.")
    if not simulator:
        if info["CFBundleIdentifier"] != bundle:
            raise SetupError("Unexpected bundle identifier. Stopped before installation.")
        run(["codesign", "--verify", "--deep", "--strict", str(app)])
    return app, info["CFBundleIdentifier"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="check prerequisites without building or installing")
    parser.add_argument("--simulator", action="store_true", help="use a local simulator instead of a physical device")
    parser.add_argument("--device", help="exact name or UDID of a matching watch")
    parser.add_argument("--team", help="Apple Team ID for automatic signing")
    parser.add_argument("--bundle-id", help="reuse your own unique app ID when upgrading")
    args = parser.parse_args()
    if args.simulator and (args.team or args.bundle_id):
        parser.error("--team and --bundle-id apply only to physical watches")
    if sys.platform != "darwin":
        raise SetupError("A Mac with the full Xcode app is required.")
    os.chdir(ROOT)
    run(["xcodebuild", "-checkFirstLaunchStatus"])
    sdk = "watchsimulator" if args.simulator else "watchos"
    print("SDK:", sdk, run(["xcrun", "--sdk", sdk, "--show-sdk-version"]).strip())
    watch = select(destinations(args.simulator), args.device, args.simulator)
    team = bundle = None
    if not args.simulator:
        team = choose_team(args.team)
        bundle = args.bundle_id or ("dev.eclipsenative.watch" + team.lower())
        if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle):
            raise SetupError("Use a reverse-DNS bundle ID, e.g. com.example.EclipseNative.")
    if args.check:
        print("Found simulator." if args.simulator else
              "Found paired watch and selected team. Signing and connectivity are checked during install.")
        return
    target = "watchOS Simulator" if args.simulator else "watchOS"
    work = ROOT / ".build" / ("Simulator" if args.simulator else "Watch")
    if args.simulator:
        run(["xcrun", "simctl", "bootstatus", watch, "-b"], timeout=180)
    else:
        lock = run(["xcrun", "devicectl", "device", "info", "lockState",
                    "--device", watch, "--timeout", "45"], timeout=55)
        if not re.search(r"passcodeRequired:\s*false", lock, re.I):
            raise SetupError("Could not confirm unlock. Wear and unlock the watch, then retry.")
    app, identifier = build(work, f"platform={target},id={watch}", args.simulator, team, bundle)
    print("Installing Eclipse Native…", flush=True)
    if args.simulator:
        run(["xcrun", "simctl", "install", watch, str(app)], timeout=120)
        run(["xcrun", "simctl", "launch", "--terminate-running-process", watch, identifier])
    else:
        run(["xcrun", "devicectl", "device", "install", "app", "--device", watch,
             "--timeout", "150", str(app)], timeout=165)
        run(["xcrun", "devicectl", "device", "process", "launch", "--device", watch,
             "--timeout", "45", identifier], timeout=60)
    print(f"Eclipse Native launched on {target}. Long-press the dial, then choose Modular face.")


if __name__ == "__main__":
    try:
        main()
    except (SetupError, OSError, sp.TimeoutExpired, ValueError, KeyError) as exc:
        sys.exit("Eclipse Native: " + str(exc))
