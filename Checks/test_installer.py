"""Run without accessing Apple services, a signing key or a physical device."""
import io
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import install


def device(kind="appleWatch", reality="physical", state="paired"):
    return {"hardwareProperties": {"deviceType": kind, "udid": "watch1", "reality": reality},
            "connectionProperties": {"pairingState": state},
            "deviceProperties": {"name": "Test Watch"}}


class InstallerTests(unittest.TestCase):
    def test_only_paired_hardware(self):
        choices = install.physical_watches([device(), device("iPhone"), device(reality="simulated"),
                                            device(state="unpaired"), {}])
        self.assertEqual(choices, [("watch1", "Test Watch")])

    def test_destinations(self):
        watches = [("one", "Lab"), ("two", "Lab")]
        for name in [None, "unknown", "Lab"]:
            with self.assertRaises(install.SetupError):
                install.select(watches, name, False)
        self.assertEqual(install.select(watches, "two", False), "two")
        choices = [("a", "Watch (42mm)"), ("b", "Watch (46 mm)")]
        self.assertEqual(install.select(choices, None, True), "b")

    def test_identity_uses_certificate_team(self):
        cert = "-----BEGIN CERTIFICATE-----\nexample\n-----END CERTIFICATE-----"
        fingerprint = "AB" * 20
        commands = [fingerprint + ' "Apple Development: Example (1234567890)"', cert,
                    "subject=CN=Example,OU=ABCDEFGHIJ,O=Example\nSHA1 Fingerprint=" + fingerprint]
        with patch.object(install, "run", side_effect=commands):
            self.assertEqual(install.signing_teams(), ["ABCDEFGHIJ"])

    def test_multiple_teams_need_selection(self):
        with patch.object(install, "signing_teams", return_value=["ABCDEFGHIJ", "0123456789"]):
            with self.assertRaises(install.SetupError):
                install.choose_team(None)
            self.assertEqual(install.choose_team("ABCDEFGHIJ"), "ABCDEFGHIJ")

    def exercise(self, options, lock="passcodeRequired: false", failure=False):
        commands = []
        def run(args, **kwargs):
            commands.append(args)
            return lock if "lockState" in args else ""
        with patch.object(sys, "argv", ["install.py"] + options), patch.object(sys, "platform", "darwin"), \
             patch.object(install, "run", side_effect=run), patch.object(install, "build",
                 return_value=("EclipseNative.app", "dev.test.watch")) as build, \
             patch.object(install, "destinations", return_value=[("one", "Apple Watch (46mm)")]), \
             patch.object(install, "signing_teams", return_value=["ABCDEFGHIJ"]), redirect_stdout(io.StringIO()):
            if failure:
                with self.assertRaises(install.SetupError):
                    install.main()
            else:
                install.main()
            return commands, build

    def test_check_is_read_only(self):
        for options in [[], ["--simulator"]]:
            commands, build = self.exercise(options + ["--check"])
            build.assert_not_called()
            self.assertFalse(any("simctl" in c or "devicectl" in c for c in commands))

    def test_lock_or_unknown_lock_prevents_install(self):
        for state in ["passcodeRequired: true", "unavailable"]:
            commands, build = self.exercise([], lock=state, failure=True)
            build.assert_not_called()
            self.assertFalse(any("install" in c for c in commands))

    def test_simulator_does_not_use_physical_device_commands(self):
        commands, build = self.exercise(["--simulator"])
        self.assertTrue(build.call_args.args[2])
        self.assertTrue(any("launch" in c for c in commands))
        self.assertFalse(any("devicectl" in c for c in commands))

    def test_update_keeps_requested_identifier(self):
        commands, build = self.exercise(["--bundle-id", "dev.test.watch"])
        self.assertEqual(build.call_args.args[-1], "dev.test.watch")
        self.assertEqual([c[3] for c in commands if "devicectl" in c], ["info", "install", "process"])
        self.assertEqual(commands[-1][-1], "dev.test.watch")
