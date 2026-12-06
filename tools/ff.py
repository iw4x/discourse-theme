#!/usr/bin/env python3
# file      : tools/ff.py
# license   : GNU GPL v3, see accompanying LICENSE.md file

# Show the forum in Firefox with the theme in the working tree.
#
# usage: ff.py [<options>] [<url>]
#
# The theme's stylesheets and scripts are compiled by Discourse, and so
# a change can only be judged on a running forum. Pushing every change
# to try it is not something we want to do, so the overall plan is to
# upload the working tree as a separate theme, PREVIEW_NAME, and to load
# the forum with Discourse's preview_theme_id parameter, which makes it
# serve that theme instead of the default one. Discourse only honors the
# parameter for staff, and only an admin can upload a theme, which is
# why we need an admin's API key. No visitor ever gets the preview, since
# the theme is neither the default nor one that users can select.
#
# Firefox then runs in a fresh profile and we drive it over Marionette,
# its remote control protocol. That needs no driver program and no
# Python packages, only the browser. The profile has no session, so the
# extension in ff/ signs the browser's requests in with the key (see
# ff/background.js).
#
# With --view we leave the window to the user and wait until it is
# closed. Otherwise we run each --run script in the page, report what
# failed while the page was up, and take the --shot screenshot. A script
# is the body of an async function, which throws to report a failure and
# may return a value for us to print as JSON (see checks/ for the ones
# that we keep). The browser is headless unless --headed asks for a
# window. Note that a headless browser seems to schedule its frames
# differently, which is fine for most checks, but not for watching an
# animation the way a user sees it.
#
# Note also that Discourse limits how many requests an admin key may make
# in a minute (max_admin_api_reqs_per_minute in its global settings), and
# the browser makes a dozen or so for each page. That is plenty for a
# check, but a long session of clicking around in --view will probably
# run into the limit, at which point the forum answers with 429.
#
# @@ A session cookie isn't held to the admin key's limit, only to the
#    forum's limits for each address. But we have no way to get one that
#    doesn't involve logging in with a password.
#
import argparse
import base64
import io
import json
import os
import shutil
import socket
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.error
import urllib.request
import uuid

# The preview theme's name, which is also how we find it again on the
# next run. It has to differ from the real theme's, which the forum would
# otherwise list twice under the same name.
#
PREVIEW_NAME = "IW4x (preview)"
USER_AGENT = "iw4x-theme-ff/1.0"

# The theme's files, by their top-level directory or name. Discourse skips
# anything that isn't a theme file, so this only saves sending the tests
# and these tools.
#
THEME_PATHS = (
    "about.json",
    "settings.yml",
    "assets/",
    "common/",
    "desktop/",
    "javascripts/",
    "locales/",
    "mobile/",
    "scss/",
    "stylesheets/",
)

tools_dir = os.path.dirname(os.path.abspath(__file__))
theme_dir = os.path.dirname(tools_dir)


# Diagnostics. A failure is thrown as Failed, which main() turns into an
# error: line and a non-zero exit status.
#
class Failed(Exception):
    pass


def fail(msg):
    raise Failed(msg)


def warn(msg):
    print(f"warning: {msg}", file=sys.stderr)


def info(msg):
    print(f"info: {msg}", file=sys.stderr)


# The forum's admin API.
#
class Forum:
    def __init__(self, origin, user, key):
        self.origin = origin
        self.user = user
        self.key = key

    # Send the request and return the decoded JSON response. Fail on an
    # HTTP error, with Discourse's error messages if the response has
    # them. Discourse puts them into an errors array, while some answers,
    # such as the one to a bad key, are plain text.
    #
    def request(self, method, path, body=None, content_type=None):
        headers = {
            "Api-Key": self.key,
            "Api-Username": self.user,
            "Accept": "application/json",
            "User-Agent": USER_AGENT,
        }

        if content_type:
            headers["Content-Type"] = content_type

        r = urllib.request.Request(
            self.origin + path, data=body, method=method, headers=headers
        )

        try:
            with urllib.request.urlopen(r, timeout=120) as resp:
                return json.load(resp)
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")

            try:
                msg = "; ".join(json.loads(msg).get("errors", [])) or msg
            except ValueError:
                pass

            fail(f"{method} {path}: {e.code} {e.reason}: {msg[:500]}")
        except urllib.error.URLError as e:
            fail(f"{method} {path}: {e.reason}")

    def get(self, path):
        return self.request("GET", path)

    def put(self, path, obj):
        return self.request(
            "PUT", path, json.dumps(obj).encode(), "application/json"
        )

    # Send the fields as multipart/form-data, which is how Discourse takes
    # a theme upload. A field whose value is a (name, bytes) pair goes as
    # a gzipped file. The standard library has no encoder for this, but
    # the format is simple enough to write out by hand.
    #
    # Note that we don't check that the boundary is absent from the data.
    # It is a random UUID, with 122 random bits, so it won't be there.
    #
    def post_form(self, path, fields):
        b = uuid.uuid4().hex
        body = io.BytesIO()

        for name, value in fields.items():
            body.write(f"--{b}\r\n".encode())

            if isinstance(value, tuple):
                fn, data = value
                body.write(
                    f'Content-Disposition: form-data; name="{name}"; '
                    f'filename="{fn}"\r\n'
                    f"Content-Type: application/gzip\r\n\r\n".encode()
                )
                body.write(data)
            else:
                body.write(
                    f'Content-Disposition: form-data; name="{name}"'
                    f"\r\n\r\n{value}".encode()
                )

            body.write(b"\r\n")

        body.write(f"--{b}--\r\n".encode())

        return self.request(
            "POST",
            path,
            body.getvalue(),
            f"multipart/form-data; boundary={b}",
        )


# Return the theme's files in the working tree as a gzipped tarball and
# the number of files in it.
#
# We go by what git sees: the files that it tracks and the untracked ones
# that it doesn't ignore, so that a new file is in before it is added. A
# file that is deleted in the working tree is still tracked, which is why
# we check that each one is there.
#
def bundle():
    try:
        out = subprocess.run(
            ["git", "ls-files", "-z", "--cached", "--others",
             "--exclude-standard"],
            cwd=theme_dir, check=True, capture_output=True,
        ).stdout
    except (OSError, subprocess.CalledProcessError) as e:
        fail(f"unable to list theme files in {theme_dir}: {e}")

    paths = sorted(
        p for p in set(out.decode().split("\0"))
        if p.startswith(THEME_PATHS) and os.path.isfile(
            os.path.join(theme_dir, p))
    )

    if "about.json" not in paths:
        fail(f"no about.json in {theme_dir}")

    buf = io.BytesIO()

    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for p in paths:
            with open(os.path.join(theme_dir, p), "rb") as f:
                data = f.read()

            if p == "about.json":
                data = json.dumps(preview_about(json.loads(data)),
                                  indent=2).encode()

            ti = tarfile.TarInfo(p)
            ti.size = len(data)
            ti.mtime = int(time.time())
            tar.addfile(ti, io.BytesIO(data))

    return buf.getvalue(), len(paths)


# Rename the theme and its color schemes in about.json.
#
# Discourse names a new theme after about.json. It also makes a copy of
# each color scheme for the theme, and these copies show up in the admin's
# list of palettes next to the real theme's, so they get a suffix as well.
#
def preview_about(about):
    about["name"] = PREVIEW_NAME
    about["color_schemes"] = {
        f"{n} (preview)": c for n, c in about.get("color_schemes", {}).items()
    }
    return about


# Upload the working tree as the preview theme and return its id.
#
# The first upload creates the theme. After that we find it by its name
# and update it in place, which is the same request that core's theme CLI
# sends (see Admin::ThemesController#import).
#
def upload(forum):
    themes = forum.get("/admin/themes.json").get("themes", [])
    ids = [t["id"] for t in themes if t.get("name") == PREVIEW_NAME]

    if len(ids) > 1:
        fail(f"{len(ids)} themes are called '{PREVIEW_NAME}', "
             f"delete all but one in the admin")

    data, n = bundle()
    fields = {"bundle": ("theme.tar.gz", data)}

    if ids:
        fields["theme_id"] = str(ids[0])

    t = forum.post_form("/admin/themes/import.json", fields)["theme"]
    info(f"uploaded {n} files as theme {t['id']} '{t['name']}'")

    if t["name"] != PREVIEW_NAME:
        fail(f"theme {t['id']} is called '{t['name']}', expected "
             f"'{PREVIEW_NAME}'")

    # Discourse takes a theme whose stylesheet or script doesn't compile,
    # and the preview then looks broken for no reason that the page would
    # show. The compiler's message stays with the file in question.
    #
    t = forum.get(f"/admin/themes/{t['id']}.json")["theme"]
    errors = [f"{f.get('file_path') or f['name']}: {f['error']}"
              for f in t.get("theme_fields", []) if f.get("error")]

    if errors:
        fail("theme doesn't compile:\n  " + "\n  ".join(errors))

    # Discourse points a new theme at the first of its color schemes and
    # leaves the dark one to the site's default. On an update it leaves
    # both alone. So we point the theme at its light and dark schemes
    # every time, which is what makes the preview show the colors in the
    # working tree.
    #
    schemes = [s for s in forum.get("/admin/color_schemes.json")
               if s.get("theme_id") == t["id"]]
    light = [s["id"] for s in schemes if not s.get("is_dark")]
    dark = [s["id"] for s in schemes if s.get("is_dark")]

    if light or dark:
        forum.put(f"/admin/themes/{t['id']}.json", {
            "theme": {
                "color_scheme_id": (light or dark)[0],
                "dark_color_scheme_id": (dark or light)[0],
            }
        })

    return t["id"]


# A Marionette connection.
#
# A message is its length in decimal, a colon, and that many bytes of
# JSON. A command goes as [0, id, name, parameters] and comes back as
# [1, id, error, result]. We send one command at a time, so we don't
# need to match the ids.
#
class Marionette:
    def __init__(self, port):
        self.sock = socket.create_connection(("127.0.0.1", port), timeout=300)
        self.file = self.sock.makefile("rb")
        self.id = 0

        hello = self.receive()

        if hello.get("marionetteProtocol") != 3:
            fail(f"unexpected Marionette greeting {hello}")

    def receive(self):
        n = b""

        while (c := self.file.read(1)) != b":":
            if not c:
                fail("Firefox closed the Marionette connection")
            n += c

        return json.loads(self.file.read(int(n)))

    def command(self, name, params=None):
        self.id += 1
        d = json.dumps([0, self.id, name, params or {}]).encode()
        self.sock.sendall(str(len(d)).encode() + b":" + d)

        _, _, err, r = self.receive()

        if err:
            fail(f"{name}: {err.get('error')}: {err.get('message')}")

        return r

    def close(self):
        self.sock.close()


# Firefox, in a profile of its own that close() removes.
#
class Firefox:
    # Start Firefox and open a Marionette session.
    #
    # With the port preference at 0, Firefox picks a free port and writes
    # it to the MarionetteActivePort file in the profile, which we wait
    # for. We give it a minute, since the first start of a new profile can
    # take a while. The other preferences keep the first-run pages and
    # the telemetry prompts out of the way.
    #
    def __init__(self, headless, scheme):
        self.dir = tempfile.mkdtemp(prefix="ff-")
        self.profile = os.path.join(self.dir, "profile")
        os.mkdir(self.profile)

        prefs = {
            "marionette.port": 0,
            "browser.shell.checkDefaultBrowser": False,
            "browser.startup.homepage_override.mstone": "ignore",
            "datareporting.policy.dataSubmissionEnabled": False,
            "toolkit.telemetry.reportingpolicy.firstRun": False,
            "layout.css.prefers-color-scheme.content-override":
                {"dark": 0, "light": 1}.get(scheme, 2),
        }

        with open(os.path.join(self.profile, "user.js"), "w") as f:
            for k, v in prefs.items():
                f.write(f"user_pref({json.dumps(k)}, {json.dumps(v)});\n")

        cmd = ["firefox", "--marionette", "--no-remote", "--new-instance",
               "--profile", self.profile]

        if headless:
            cmd.append("--headless")

        try:
            self.proc = subprocess.Popen(
                cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as e:
            self.cleanup()
            fail(f"unable to start firefox: {e}")

        pf = os.path.join(self.profile, "MarionetteActivePort")

        for _ in range(600):
            if self.proc.poll() is not None:
                self.cleanup()
                fail(f"firefox exited with code {self.proc.returncode}")

            try:
                with open(pf) as f:
                    port = int(f.read())
                break
            except (OSError, ValueError):
                time.sleep(0.1)
        else:
            self.close()
            fail("firefox didn't start Marionette within a minute")

        self.m = Marionette(port)
        self.m.command("WebDriver:NewSession", {
            "capabilities": {"alwaysMatch": {"pageLoadStrategy": "normal"}}})
        self.m.command("WebDriver:SetTimeouts",
                       {"script": 120000, "pageLoad": 120000})

    # Install the extension, with this run's configuration written next to
    # it (see ff/background.js). The configuration holds the API key, and
    # so the copy goes into our directory, which close() removes.
    #
    def install(self, config):
        ext = os.path.join(self.dir, "ext")
        shutil.copytree(os.path.join(tools_dir, "ff"), ext)

        with open(os.path.join(ext, "config.js"), "w") as f:
            f.write(f"const config = {json.dumps(config)};\n")

        self.m.command("Addon:Install", {"path": ext, "temporary": True})

    # Make the viewport the given size. Marionette sizes the window, which
    # adds its frame and toolbars, so we measure the difference and add it
    # on.
    #
    def size(self, w, h):
        self.m.command("WebDriver:SetWindowRect", {"width": w, "height": h})
        iw, ih = self.script(
            "return [window.innerWidth, window.innerHeight];")["value"]

        if (iw, ih) != (w, h):
            self.m.command("WebDriver:SetWindowRect",
                           {"width": 2 * w - iw, "height": 2 * h - ih})

    def navigate(self, url):
        self.m.command("WebDriver:Navigate", {"url": url})

    # Run the source in the page as the body of an async function and
    # return {"value": ...} or, if it throws, {"error": message}.
    #
    def script(self, src):
        return self.m.command("WebDriver:ExecuteAsyncScript", {
            "script": (
                "const resolve = arguments[arguments.length - 1];\n"
                "(async () => {\n" + src + "\n})().then(\n"
                "  (v) => resolve({ value: v === undefined ? null : v }),\n"
                "  (e) => resolve({ error: String((e && e.message) || e) })"
                ");"
            ),
            "args": [],
        })["value"]

    # Wait until Discourse has rendered the page. The document's load
    # event comes well before that, since the page is an Ember app, but
    # core removes its splash screen (#d-splash) once the first route is
    # in place.
    #
    def ready(self, timeout=60):
        r = self.script(f"""
            const end = Date.now() + {timeout * 1000};
            while (Date.now() < end) {{
              if (document.readyState === "complete" &&
                  document.querySelector("#main-outlet") &&
                  !document.querySelector("#d-splash")) {{
                return true;
              }}
              await new Promise((r) => setTimeout(r, 100));
            }}
            return false;
        """)

        if not r.get("value"):
            fail(f"page didn't finish loading within {timeout} seconds")

    # Return the requests that failed and the errors that the page
    # reported (see ff/content.js).
    #
    # Note that the requests are the browser's since it started, while the
    # errors are the current page's only, since each page that the browser
    # loads gets a fresh content script.
    #
    def report(self):
        r = self.script("""
            return await new Promise((resolve) => {
              document.addEventListener(
                "ff:reported", (e) => resolve(JSON.parse(e.detail)),
                { once: true });
              document.dispatchEvent(new CustomEvent("ff:report"));
            });
        """)

        if "error" in r:
            fail(f"unable to get the page's report: {r['error']}")

        return r["value"]

    def screenshot(self, path):
        png = self.m.command("WebDriver:TakeScreenshot",
                             {"full": False, "hash": False})["value"]

        with open(path, "wb") as f:
            f.write(base64.b64decode(png))

    # Wait for the user to close the browser, which closing its last
    # window does.
    #
    def wait(self):
        self.proc.wait()

    def close(self):
        if getattr(self, "m", None):
            try:
                self.m.command("Marionette:Quit", {"flags": ["eForceQuit"]})
            except (Failed, OSError):
                pass
            self.m.close()

        try:
            self.proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()

        self.cleanup()

    def cleanup(self):
        shutil.rmtree(self.dir, ignore_errors=True)


def options():
    p = argparse.ArgumentParser(
        prog="ff.py",
        description="Show the forum in Firefox with the theme in the "
                    "working tree.")

    p.add_argument("url", nargs="?", default="/latest",
                   help="page to load, absolute or relative to the origin "
                        "(default /latest)")
    p.add_argument("--origin", default="https://forum.iw4x.io",
                   help="forum origin (default %(default)s)")
    p.add_argument("--user", default="wroy",
                   help="admin user that the key belongs to "
                        "(default %(default)s)")
    p.add_argument("--key-file",
                   default=os.path.expanduser("~/.config/iw4x-forum/api-key"),
                   help="file with the admin API key (default %(default)s)")
    p.add_argument("--live", action="store_true",
                   help="don't upload, look at the live theme")
    p.add_argument("--view", action="store_true",
                   help="open a visible window and wait until it is closed")
    p.add_argument("--headed", action="store_true",
                   help="run the scripts and take the screenshot in a "
                        "visible window")
    p.add_argument("--scheme", choices=("dark", "light", "system"),
                   default="dark", help="color scheme (default %(default)s)")
    p.add_argument("--size", default="1600x1000", metavar="WxH",
                   help="viewport size (default %(default)s)")
    p.add_argument("--run", action="append", default=[], metavar="FILE",
                   help="run the script in the page, repeat for several")
    p.add_argument("--shot", metavar="PNG",
                   help="save a screenshot of the viewport after the scripts")
    p.add_argument("--settle", type=float, default=1.0, metavar="SEC",
                   help="wait after the page has loaded (default %(default)s)")

    o = p.parse_args()

    try:
        o.width, o.height = (int(x) for x in o.size.lower().split("x"))
    except ValueError:
        p.error(f"invalid --size value '{o.size}'")

    if o.view and (o.run or o.shot):
        p.error("--view can't be combined with --run and --shot")

    if not o.url.startswith(("http://", "https://")):
        o.url = o.origin + "/" + o.url.lstrip("/")

    return o


def main():
    o = options()

    try:
        with open(o.key_file) as f:
            key = f.read().strip()
    except OSError as e:
        fail(f"unable to read API key from {o.key_file}: {e.strerror}")

    if not key:
        fail(f"{o.key_file} is empty")

    forum = Forum(o.origin, o.user, key)
    theme = None if o.live else upload(forum)

    # Read the scripts before we start the browser, so that a mistyped path
    # doesn't cost us a browser start.
    #
    scripts = []

    for path in o.run:
        try:
            with open(path) as f:
                scripts.append((path, f.read()))
        except OSError as e:
            fail(f"unable to read {path}: {e.strerror}")

    ff = Firefox(headless=not (o.view or o.headed), scheme=o.scheme)

    try:
        ff.install({"origin": o.origin, "user": o.user, "key": key,
                    "theme": theme})
        ff.size(o.width, o.height)

        # The window is the user's from here on. We drop the Marionette
        # connection, so that close() doesn't quit the browser, and wait.
        #
        if o.view:
            ff.navigate(o.url)
            info("close the window to quit")
            ff.m.close()
            ff.m = None
            ff.wait()
            return 0

        ff.navigate(o.url)
        ff.ready()
        time.sleep(o.settle)

        failed = 0

        for path, src in scripts:
            r = ff.script(src)

            if "error" in r:
                failed += 1
                print(f"{path}: FAIL: {r['error']}")
            else:
                v = r["value"]
                print(f"{path}: ok" + ("" if v is None else
                                       ": " + json.dumps(v, indent=2)))

        # A page can look right and still have lost a request on the way,
        # and so we report these whether the scripts passed or not. They
        # don't fail the run, since some of them may well not be ours.
        #
        r = ff.report()

        for f in r["requests"]:
            warn(f"request failed: {f}")

        for e in r["errors"]:
            warn(f"page error: {e}")

        if o.shot:
            ff.screenshot(o.shot)
            info(f"saved {o.shot}")

        return 1 if failed else 0
    finally:
        ff.close()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Failed as e:
        print(f"error: {e}", file=sys.stderr)
        sys.exit(1)
    except KeyboardInterrupt:
        sys.exit(130)
