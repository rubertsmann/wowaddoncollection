"""Tests for the shared pipeline: python -m unittest discover -s tools/pipeline/tests   (from the repo root)."""
import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import build  # noqa: E402
import deploy  # noqa: E402
import new_addon  # noqa: E402
import wowpipe  # noqa: E402


def git(root, *args):
    subprocess.run(["git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", "-c", "core.autocrlf=false"]
                   + list(args), cwd=root, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def quiet(function, *args):
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as errors:
        code = function(*args)
    return code, errors.getvalue()


class Repo(unittest.TestCase):
    """A throw-away monorepo with one scaffolded addon (TestAddon in testaddon/), committed."""

    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="wowpipe-")
        self.addCleanup(self.remove, self.root)
        with open(os.path.join(self.root, "README.md"), "w") as handle:
            handle.write("| Folder | Addon | Latest |\n|---|---|---|\n| [`x/`](x/README.md) | X | - |\n")
        git(self.root, "init", "-q")
        new_addon.create(self.root, "TestAddon", "Test Addon", "A test addon.")
        git(self.root, "add", "-A")
        git(self.root, "commit", "-qm", "scaffold")
        self.addon = wowpipe.Addon("testaddon", self.root)

    def remove(self, path):
        if os.path.isdir(path):
            wowpipe.remove_tree(path)

    def write(self, relative, data):
        path = os.path.join(self.root, relative)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as handle:
            handle.write(data)


class ScaffoldTest(Repo):
    def test_scaffold_has_the_pipeline_files_and_readme_row(self):
        for relative in ["TestAddon.toc", "Core/Base/Init.lua", "Core/Commands.lua", "tests/run.lua", "tools/pipeline.json",
                         "tools/curseforge.json", "CHANGELOG.md", "README.md", ".gitignore", "features/INDEX.md", "bugs/INDEX.md"]:
            self.assertTrue(os.path.isfile(os.path.join(self.root, "testaddon", relative)), relative)
        self.assertIn("[`testaddon/`]", wowpipe.read_text(os.path.join(self.root, "README.md")))
        self.assertEqual(self.addon.version, "0.1.0")

    def test_scaffold_refuses_an_existing_folder_and_bad_names(self):
        with self.assertRaises(wowpipe.PipelineError):
            new_addon.create(self.root, "TestAddon", "T", "n")
        with self.assertRaises(wowpipe.PipelineError):
            new_addon.create(self.root, "bad name", "T", "n")

    @unittest.skipUnless(shutil.which("luajit"), "luajit not on PATH")
    def test_scaffolded_lua_tests_pass(self):
        result = subprocess.run(["luajit", "tests/run.lua"], cwd=os.path.join(self.root, "testaddon"),
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode, 0, result.stdout.decode())
        self.assertIn("passed, 0 failed", result.stdout.decode())


class BuildTest(Repo):
    def test_same_commit_same_bytes(self):
        first = build.build(self.addon)[1]
        second = build.build(wowpipe.Addon("testaddon", self.root))[1]
        self.assertEqual(first, second)
        with zipfile.ZipFile(io.BytesIO(first)) as archive:
            names = archive.namelist()
            self.assertTrue(all(name.startswith("TestAddon/") for name in names))
            self.assertIn("TestAddon/TestAddon.toc", names)
            self.assertFalse(any("/tests/" in name or "/tools/" in name for name in names))
            self.assertEqual({info.date_time for info in archive.infolist()}, {wowpipe.FIXED_DATE})

    def test_crlf_files_ship_with_lf(self):
        self.write("testaddon/Core/Commands.lua", b"-- a\r\n-- b\r\n")
        git(self.root, "commit", "-qam", "crlf")
        files = build.build(self.addon)[0]
        self.assertEqual(files["Core/Commands.lua"], b"-- a\n-- b\n")

    def test_uncommitted_shipped_file_is_refused(self):
        self.write("testaddon/Core/New.lua", b"-- new\n")
        with self.assertRaises(wowpipe.PipelineError):
            build.build(self.addon)
        self.assertIn("Core/New.lua", build.build(self.addon, allow_dirty=True)[0])

    def test_failing_prebuild_stops_build_and_deploy(self):
        import json
        path = os.path.join(self.root, "testaddon", "tools", "pipeline.json")
        with open(path, encoding="utf-8") as handle:
            config = json.load(handle)
        config["prebuild"] = [{"run": ["{python}", "-c", "import sys; print('stale'); sys.exit(3)"]}]
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(config, handle)
        addon = wowpipe.Addon("testaddon", self.root)
        with self.assertRaisesRegex(wowpipe.PipelineError, "prebuild .* failed \\(exit 3\\):\n  stale"):
            build.build(addon, allow_dirty=True)
        with self.assertRaises(wowpipe.PipelineError):
            deploy.deploy_once(addon, os.path.join(self.root, "AddOns"), False, [], log=lambda message: None)
        config["prebuild"][0]["run"][2] = "pass"
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(config, handle)
        build.build(wowpipe.Addon("testaddon", self.root), allow_dirty=True)

    def test_toc_naming_a_missing_file_fails(self):
        toc = os.path.join(self.root, "testaddon", "TestAddon.toc")
        with open(toc, "a") as handle:
            handle.write("Core\\Missing.lua\n")
        git(self.root, "commit", "-qam", "missing")
        with self.assertRaisesRegex(wowpipe.PipelineError, "Missing.lua"):
            build.build(self.addon)

    def test_xml_naming_a_missing_file_fails(self):
        self.write("testaddon/Core/Load.xml", b'<Ui><Script file="Gone.lua"/></Ui>\n')
        git(self.root, "add", "-A"); git(self.root, "commit", "-qm", "xml")
        with self.assertRaisesRegex(wowpipe.PipelineError, "Gone.lua"):
            build.build(self.addon)

    def test_embed_ships_as_real_files(self):
        self.write("lib/MyLib/MyLib.xml", b'<Ui><Script file="Core.lua"/></Ui>\n')
        self.write("lib/MyLib/Core.lua", b"-- lib\n")
        self.addon.embeds = [{"from": "../lib/MyLib", "to": "Libs/MyLib"}]
        git(self.root, "add", "-A"); git(self.root, "commit", "-qm", "lib")
        files = build.build(self.addon)[0]
        self.assertEqual(files["Libs/MyLib/Core.lua"], b"-- lib\n")

    def test_cli_keeps_a_released_zip_and_checks_it(self):
        self.assertEqual(quiet(build.main, ["testaddon", "--root", self.root])[0], 0)
        self.assertEqual(quiet(build.main, ["testaddon", "--root", self.root, "--check"])[0], 0)
        self.assertEqual(quiet(build.main, ["testaddon", "--root", self.root])[0], 0, "same bytes: no-op")
        self.write("testaddon/README.md", b"changed\n")
        git(self.root, "commit", "-qam", "readme")
        code, errors = quiet(build.main, ["testaddon", "--root", self.root])
        self.assertEqual(code, 1)
        self.assertIn("--force", errors)
        self.assertEqual(quiet(build.main, ["testaddon", "--root", self.root, "--check"])[0], 1)


class DevBuildTest(Repo):
    def test_dev_toc(self):
        files = wowpipe.dev_files(self.addon, build.build(self.addon)[0])
        self.assertNotIn("TestAddon.toc", files)
        toc = files["TestAddon-Dev.toc"].decode()
        self.assertIn("## Version: 0.1.0-dev", toc)
        self.assertIn("## SavedVariables: TestAddonDevDB\n## X-Build: dev", toc)
        self.assertIn("## Title: Test Addon (dev)", toc)
        self.assertNotIn("TestAddonDB", toc)
        wowpipe.validate(self.addon, files, "TestAddon-Dev.toc", "dev")

    def test_dev_title_follows_the_live_title(self):
        toc = wowpipe.dev_toc(self.addon, "## Interface: 1\n## Title: Shown Name\n## Version: 1.0.0\n## SavedVariables: TestAddonDB\n")
        self.assertIn("## Title: Shown Name (dev)\n", toc)
        self.assertNotIn("TestAddonDB", toc)

    def test_dev_replace_fails_loudly_when_the_text_is_gone(self):
        self.addon.dev = dict(self.addon.dev, replace={"README.md": [["NOT THERE", "x"]]})
        with self.assertRaisesRegex(wowpipe.PipelineError, "NOT THERE"):
            wowpipe.dev_files(self.addon, build.build(self.addon)[0])

    def test_dev_only_files_stay_out_of_the_live_build(self):
        name = "Core/Commands.lua"
        self.addon.dev = dict(self.addon.dev, only=[name])
        live = build.build(self.addon)[0]
        self.assertNotIn(name, live)
        self.assertNotIn(name, wowpipe.toc_files(live["TestAddon.toc"].decode()))
        dev = wowpipe.dev_files(self.addon, wowpipe.collect(self.addon))
        self.assertIn(name, dev)
        self.assertIn(name, wowpipe.toc_files(dev["TestAddon-Dev.toc"].decode()))
        self.addon.dev = dict(self.addon.dev, only=["Core/Gone.lua"])
        with self.assertRaisesRegex(wowpipe.PipelineError, "Core/Gone.lua"):
            build.build(self.addon)

    def test_live_toc_with_build_flag_is_refused(self):
        files = build.build(self.addon)[0]
        files["TestAddon.toc"] += b"## X-Build: dev\n"
        with self.assertRaisesRegex(wowpipe.PipelineError, "build flag"):
            wowpipe.validate(self.addon, files, "TestAddon.toc", "live")


class DeployTest(Repo):
    def setUp(self):
        super().setUp()
        self.wow = os.path.join(self.root, "wow")
        self.addons = os.path.join(self.wow, "_forever_", "Interface", "AddOns")
        os.makedirs(self.addons)

    def test_deploy_copies_the_dev_build_and_prunes(self):
        self.assertEqual(quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow])[0], 0)
        target = os.path.join(self.addons, "TestAddon-Dev")
        self.assertTrue(os.path.isfile(os.path.join(target, "TestAddon-Dev.toc")))
        self.assertFalse(os.path.exists(os.path.join(target, "TestAddon.toc")))
        self.assertTrue(os.path.isfile(os.path.join(self.root, "testaddon", "TestAddon-Dev.toc")), "repo dev TOC")
        self.write("wow/_forever_/Interface/AddOns/TestAddon-Dev/Stale.lua", b"--")
        self.write("testaddon/Core/Untracked.lua", b"-- new\n")
        quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow])
        self.assertFalse(os.path.exists(os.path.join(target, "Stale.lua")))
        self.assertTrue(os.path.isfile(os.path.join(target, "Core", "Untracked.lua")), "untracked files are deployed")

    def test_old_junction_is_replaced_and_the_repo_survives(self):
        link = os.path.join(self.addons, "TestAddon-Dev")
        wowpipe.make_junction(link, os.path.join(self.root, "testaddon"))
        self.assertEqual(quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow])[0], 0)
        self.assertFalse(wowpipe.is_link(link))
        self.assertTrue(os.path.isfile(os.path.join(self.root, "testaddon", "TestAddon.toc")), "repo untouched")
        self.assertTrue(os.path.isfile(os.path.join(self.root, "testaddon", "tests", "run.lua")), "repo untouched")

    def test_foreign_folder_needs_force_and_inner_junctions_are_not_followed(self):
        target = os.path.join(self.addons, "TestAddon-Dev")
        os.makedirs(target)
        keep = os.path.join(self.root, "keep")
        self.write("keep/precious.txt", b"keep me")
        wowpipe.make_junction(os.path.join(target, "Core"), keep)
        self.assertEqual(quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow])[0], 1)
        self.assertEqual(quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow, "--force"])[0], 0)
        self.assertTrue(os.path.isfile(os.path.join(keep, "precious.txt")), "junction target untouched")
        self.assertTrue(os.path.isfile(os.path.join(target, "Core", "Base", "Init.lua")))

    def test_live_install_from_the_zip(self):
        quiet(build.main, ["testaddon", "--root", self.root])
        self.assertEqual(quiet(deploy.main, ["testaddon", "--root", self.root, "--wow-dir", self.wow, "--live"])[0], 0)
        self.assertTrue(os.path.isfile(os.path.join(self.addons, "TestAddon", "TestAddon.toc")))

    def test_addon_without_dev_deploys_under_its_own_name(self):
        self.addon.dev = None
        folder, files = deploy.deploy_once(self.addon, self.addons, False, [], log=lambda message: None)
        self.assertEqual(folder, "TestAddon")
        self.assertTrue(os.path.isfile(os.path.join(self.addons, "TestAddon", "TestAddon.toc")))


if __name__ == "__main__":
    unittest.main()
