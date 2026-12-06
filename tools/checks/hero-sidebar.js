// file      : tools/checks/hero-sidebar.js
// license   : GNU GPL v3, see accompanying LICENSE.md file

// Check the map scene against the sidebar on the banner's page (see
// hero.scss). The scene spans the whole window with the sidebar open as
// well as closed, the open sidebar paints the margin beside it, and the
// sidebar opens and closes at once, without core's slide.
//
// ff.py runs this file in the page as an async function's body and takes
// a throw for a failure (see ff.py). Note that the scene needs WebGL 2.
// Headless Firefox has it on the machine where we wrote this, but
// probably not everywhere, and without it the theme renders no scene and
// we fail right away.
//
const wait = async (what, test, ms = 15000) => {
  const end = Date.now() + ms;

  while (Date.now() < end) {
    const v = test();

    if (v) {
      return v;
    }

    await new Promise((r) => setTimeout(r, 50));
  }

  throw new Error(`timed out waiting for ${what}`);
};

const frame = () => new Promise((r) => requestAnimationFrame(r));

const host = await wait("the scene", () =>
  document.querySelector(".iw4x-hero[data-ready]")
);

const sidebar = document.querySelector(
  "#main-outlet-wrapper > .sidebar-wrapper"
);
const main = document.querySelector("#main-outlet");
const open = () => document.body.classList.contains("has-sidebar-page");

const toggle = document.querySelector(
  ".header-sidebar-toggle button, button.btn-sidebar-toggle"
);

if (!toggle) {
  throw new Error("no sidebar toggle in the header");
}

// Check that the scene spans the window, allowing a pixel for rounding.
//
const span = (when) => {
  const r = host.getBoundingClientRect();
  const w = document.documentElement.clientWidth;

  if (Math.abs(r.left) > 1 || Math.abs(r.right - w) > 1) {
    throw new Error(
      `${when}, scene spans ${r.left}..${r.right}, expected 0..${w}`
    );
  }
};

// Check that the open sidebar paints the margin up to the window's left
// edge, and that the closed one paints nothing. A shadow has no box that
// we could measure, so we go by its offset and spread, whose sum is how
// far it reaches to the left.
//
const panel = (when) => {
  const s = getComputedStyle(sidebar);

  if (!open()) {
    const clear = /(^transparent$|, 0\)$)/.test(s.backgroundColor);

    if (s.boxShadow !== "none" || !clear) {
      throw new Error(
        `${when}, closed sidebar paints ${s.backgroundColor} ${s.boxShadow}`
      );
    }

    return;
  }

  const [x, , , spread] = (s.boxShadow.match(/-?[\d.]+px/g) || []).map(
    parseFloat
  );
  const left = sidebar.getBoundingClientRect().left + x - spread;

  if (!(left <= 0)) {
    throw new Error(`${when}, sidebar's shadow starts at ${left}, not at 0`);
  }
};

// Toggle the sidebar and check that the layout is final in the next frame.
//
// Core marks a toggle with the sidebar-animate class on the body, for as
// long as its slide would take (250ms). So once the class is there, we
// measure the content column and the sidebar, and again well after the
// slide would be over. If anything moved in between, the slide is back.
// Note that core adds the class even with the slide turned off, which is
// what lets us tell the two apart.
// The scene follows the layout through a resize observer, which may well
// lag the layout by a frame, so we give it a moment.
//
const flip = async (when) => {
  toggle.click();
  await wait(when, () => document.body.classList.contains("sidebar-animate"));
  await frame();

  const now = [main.getBoundingClientRect().left, sidebar.offsetWidth];

  await new Promise((r) => setTimeout(r, 400));

  const later = [main.getBoundingClientRect().left, sidebar.offsetWidth];

  if (Math.abs(now[0] - later[0]) > 1 || Math.abs(now[1] - later[1]) > 1) {
    throw new Error(
      `${when}, layout went from ${now} to ${later} after the toggle`
    );
  }

  await wait("the scene to follow", () => {
    try {
      span(when);
      return true;
    } catch {
      return false;
    }
  }, 2000).catch(() => span(when));

  panel(when);
};

// Core remembers whether the user closed the sidebar, so it may well
// start out closed.
//
if (!open()) {
  await flip("opening the sidebar first");
}

span("with the sidebar open");
panel("with the sidebar open");

await flip("closing the sidebar");
await flip("opening the sidebar");
