// file      : javascripts/discourse/lib/hero-scene.js
// license   : GNU GPL v3, see accompanying LICENSE.md file

// Map scene behind the welcome banner.
//
// The website (iw4x.io) flies a camera over a multiplayer map behind
// its hero, and we show the same scene behind the banner with the
// search field. Everything except the code below comes from the website
// at run time: scene.js with the three.js that it imports, the shots
// (where the camera goes on each map), and the map's bundle. The
// bundles add up to some 175MB, and so we keep one copy of them, on the
// website, which also lets the browser and Cloudflare share the cache
// between the two sites. The catch is that the website has to send
// Access-Control-Allow-Origin for the forum. Without it the browser
// refuses the module, and WebGL refuses the textures.
//
// The scene is decoration, and so a failure leaves the banner as it is
// without us. We don't load anything without WebGL 2. Nor do we load
// anything for a user who asked to save data. If the load fails, we say
// so on the console and don't try again until the next page load, since
// the website is unlikely to have recovered in the meantime.
//
// Discourse is a single page application, so the banner goes away when
// the user leaves the home page and comes back with a new element when
// they return. So what we do is keep one scene per page load and move
// its canvas into whichever banner attaches it. We only start loading
// once a banner is displayed and the browser is idle, and we only draw
// while somebody can see the result.
//

// How long, in milliseconds, we keep the scene after its last banner
// went away. Loading it again is mostly served from the HTTP cache, but
// the textures still have to go to the GPU again, and that probably
// costs more than the memory that we hold meanwhile. Thirty seconds
// should cover a look at a topic and the way back.
//
const disposeDelay = 30000;

// What we load and from where. The tests replace these, so that they
// stay off the network and don't need a GPU.
//
export const loader = {
  // Import scene.js and return its module.
  //
  // Note that this is a real import(): Discourse bundles a theme into a
  // module script, and its bundler only rewrites import declarations
  // (checked with 2026.12.0). The page's CSP lets it through since the
  // import inherits the nonce that its script carries.
  //
  importScene(origin) {
    return import(`${origin}scene.js`);
  },

  // Return true if the browser gives us a WebGL 2 context. Browsers
  // only keep a limited number of contexts alive, so we release the
  // test context right away.
  //
  webgl2() {
    try {
      const gl = document.createElement("canvas").getContext("webgl2");
      gl?.getExtension("WEBGL_lose_context")?.loseContext();
      return !!gl;
    } catch {
      return false;
    }
  },

  // Return the shots, keyed by map name.
  //
  async fetchShots(origin) {
    const r = await fetch(`${origin}shots.json`);

    if (!r.ok) {
      throw new Error(`unable to fetch shots.json: ${r.status}`);
    }

    return r.json();
  },
};

let webgl2;

// Return true if we should show this user the scene from origin.
//
// The origin is the website's hero directory, and we resolve file names
// against it, so it has to end with a slash. We also insist on https,
// except for a loopback server during development. The WebGL check
// creates a context, which is why we only make it once.
//
export function supported(origin) {
  if (navigator.connection?.saveData) {
    return false;
  }

  try {
    const u = new URL(origin);
    const loopback = u.hostname === "localhost" || u.hostname === "127.0.0.1";

    if (
      !origin.endsWith("/") ||
      (u.protocol !== "https:" && !(u.protocol === "http:" && loopback))
    ) {
      return false;
    }
  } catch {
    return false;
  }

  webgl2 ??= loader.webgl2();
  return webgl2;
}

let current = null;

// Show the scene in host and return the function that takes it away
// again. The host has to be absolutely positioned against the page (see
// place()).
//
export function attach(host, origin) {
  current ??= new HeroScene(origin);
  current.attach(host);

  const s = current;
  return () => s.detach(host);
}

// Drop the scene, along with its GPU memory and its listeners. This is
// for the tests, which want each test to start from scratch.
//
export function reset() {
  current?.destroy();
  current = null;
  webgl2 = undefined;
}

// The scene moves through these states:
//
// idle      nothing loaded
// waiting   for the browser to be idle
// loading   fetching and uploading to the GPU
// ready     drawing whenever it has a host
// failed    until the page loads again
//
// Disposing takes a ready scene back to idle, and the next banner then
// loads it again.
//
class HeroScene {
  origin;
  host = null;
  wrap = null; // The banner's wrap (see place()).
  canvas = null;
  scene = null; // What createScene() returned.
  shot = null;
  state = "idle";

  running = false;
  visible = false;
  raf = 0;
  clock = 0; // Seconds into the shot.
  prev = 0;
  size = { w: 0, h: 0 };
  timer = 0;

  reduce = matchMedia("(prefers-reduced-motion: reduce)");

  constructor(origin) {
    this.origin = origin;

    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.intersectionObserver = new IntersectionObserver((es) => {
      this.visible = es[es.length - 1].isIntersecting;
      this.update();
    });

    this.onVisibility = () => this.update();
    this.onReduce = () => {
      this.update();

      if (this.state === "ready") {
        this.frame(performance.now());
      }
    };

    document.addEventListener("visibilitychange", this.onVisibility);
    this.reduce.addEventListener("change", this.onReduce);
  }

  attach(host) {
    clearTimeout(this.timer);

    // Ember may well render the next banner before it tears down the
    // previous one, in which case we detach the previous host first.
    //
    if (this.host) {
      this.detach(this.host);
      clearTimeout(this.timer);
    }

    // Watch what the host's place depends on, which is the banner's wrap
    // and, for the window's width, the document. Then place the host right
    // away, since request() goes by whether the host is displayed.
    //
    this.host = host;
    this.wrap = document.querySelector(".welcome-banner__wrap");
    this.resizeObserver.observe(document.documentElement);

    if (this.wrap) {
      this.resizeObserver.observe(this.wrap);
    }

    this.place();
    this.intersectionObserver.observe(host);

    if (this.state === "ready") {
      this.show();
    } else {
      this.request();
    }
  }

  detach(host) {
    if (this.host !== host) {
      return;
    }

    this.stop();
    this.canvas?.remove();
    this.resizeObserver.disconnect();
    this.intersectionObserver.disconnect();
    delete host.dataset.ready;
    this.host = null;
    this.wrap = null;
    this.visible = false;

    this.timer = setTimeout(() => this.dispose(), disposeDelay);
  }

  destroy() {
    clearTimeout(this.timer);

    if (this.host) {
      this.detach(this.host);
      clearTimeout(this.timer);
    }

    this.dispose();
    document.removeEventListener("visibilitychange", this.onVisibility);
    this.reduce.removeEventListener("change", this.onReduce);
  }

  // Start loading if the host is displayed. Core hides the banner on
  // narrow screens, and there we would download several megabytes for
  // nothing. If the banner shows up later, the resize observer calls us
  // again.
  //
  // We then wait for the browser to be idle, so that the scene doesn't
  // compete with the page while it loads. Safari, last we looked, has
  // no requestIdleCallback(), and there a short delay will have to do.
  //
  request() {
    if (
      this.state !== "idle" ||
      !this.host ||
      this.host.getClientRects().length === 0
    ) {
      return;
    }

    this.state = "waiting";

    const go = () => this.load();

    if (window.requestIdleCallback) {
      requestIdleCallback(go, { timeout: 2000 });
    } else {
      setTimeout(go, 200);
    }
  }

  async load() {
    this.state = "loading";

    let canvas;

    try {
      const [{ createScene }, shots] = await Promise.all([
        loader.importScene(this.origin),
        loader.fetchShots(this.origin),
      ]);

      const names = Object.keys(shots);
      const name = names[Math.floor(Math.random() * names.length)];
      this.shot = shots[name];

      // A disposed scene loses its context a moment later, by which
      // time a new scene may be loading. So only the current canvas
      // counts.
      //
      canvas = document.createElement("canvas");
      canvas.addEventListener("webglcontextlost", () => {
        if (canvas === this.canvas) {
          this.lost();
        }
      });

      this.scene = await createScene(canvas, {
        base: new URL(`maps/${name}/`, this.origin).href,
        params: this.shot.grade,
      });
    } catch (e) {
      this.state = "failed";
      // eslint-disable-next-line no-console
      console.warn(
        `iw4x hero: unable to load the scene from ${this.origin}: ${e}`
      );
      return;
    }

    this.canvas = canvas;
    this.state = "ready";

    // Start somewhere random along the shot, so that two visits seldom
    // open on the same view. With reduced motion this is also the only
    // frame that the user gets.
    //
    this.clock = Math.random() * this.shot.period;

    // The banner may have gone away during the load, in which case we
    // keep the scene for a while, in case it comes back.
    //
    if (this.host) {
      this.show();
    } else {
      clearTimeout(this.timer);
      this.timer = setTimeout(() => this.dispose(), disposeDelay);
    }
  }

  // Put the canvas into the host. We draw the first frame before we
  // mark the host ready, since the stylesheet fades the host in on that
  // mark and an empty canvas would fade in as a black strip.
  //
  show() {
    this.host.prepend(this.canvas);
    this.size = { w: 0, h: 0 }; // The new host may have a new size.
    this.resize();
    this.frame(performance.now());
    this.update();
    this.host.dataset.ready = "";
  }

  // Free the GPU memory now. Waiting for the garbage collector to get
  // to the context could take a while, and the browser's limit on live
  // contexts counts it until then.
  //
  dispose() {
    this.stop();

    if (this.scene) {
      this.scene.renderer.dispose();
      this.scene.renderer.forceContextLoss();
    }

    this.canvas?.remove();
    this.canvas = null;
    this.scene = null;
    this.shot = null;

    if (this.state !== "failed") {
      this.state = "idle";
    }
  }

  // The browser took the context away, typically after a GPU reset.
  // Restoring it would mean uploading everything again, which is what a
  // fresh load does anyway. So we go back to the plain banner. The next
  // resize loads the scene from scratch, and so does the next banner.
  //
  lost() {
    if (this.host) {
      delete this.host.dataset.ready;
    }

    this.dispose();
  }

  // Lay the host over the banner and return true. While the banner is
  // hidden, hide the host as well and return false.
  //
  // The stylesheet keeps the host across the window (see iw4x-hero.gjs),
  // and so only its top and height are ours to set. The top is the main
  // outlet's, which is where the header ends. The stylesheet moves the
  // outlet's top padding into the wrap (see hero.scss), so that is
  // normally the wrap's top as well, but going by the outlet keeps the
  // scene under the header whatever core puts above the banner. The
  // bottom is a little above the wrap's, so that the scene has faded out
  // before the toolbar under the banner starts. The stylesheet sets that
  // room as the host's bottom margin, which does nothing to a host whose
  // top and height are set, and which we only read for its length.
  //
  // Both edges are in page coordinates, which scrolling doesn't change,
  // so the host only needs placing when the layout changes. Note that
  // core hides the banner on narrow screens, and the host, being outside
  // the banner, then has to be hidden as well.
  //
  place() {
    const host = this.host;
    const wrap = this.wrap?.getBoundingClientRect();
    const outlet = document
      .querySelector("#main-outlet")
      ?.getBoundingClientRect();

    if (!wrap || !outlet || !this.wrap.getClientRects().length) {
      host.hidden = true;
      return false;
    }

    const gap = parseFloat(getComputedStyle(host).marginBlockEnd) || 0;
    const top = outlet.top + window.scrollY;
    const bottom = wrap.bottom + window.scrollY - gap;

    host.hidden = false;
    host.style.top = `${top}px`;
    host.style.height = `${Math.max(0, bottom - top)}px`;

    return true;
  }

  // Place the host (see place()) and size the drawing buffer to match.
  // The host's width is the page's, which leaves the scrollbar out, where
  // the viewport units would not.
  //
  // Note that the field of view has to be set before setSize(), which
  // is what updates the camera's projection. The pixel ratio cap is the
  // website's (see its hero/main.js).
  //
  resize() {
    const host = this.host;

    if (!host) {
      return;
    }

    if (!this.place()) {
      return;
    }

    if (this.state !== "ready") {
      this.request();
      return;
    }

    const w = host.clientWidth;
    const h = host.clientHeight;

    if (!w || !h || (w === this.size.w && h === this.size.h)) {
      return;
    }

    this.size = { w, h };
    this.scene.camera.fov = fov(w / h);
    const ratio = Math.min(devicePixelRatio || 1, w > 1200 ? 1.5 : 2);
    this.scene.setSize(w, h, ratio);

    if (!this.running) {
      this.frame(performance.now()); // Redraw the still frame.
    }
  }

  // Animate while the host is on screen and the tab is visible, unless
  // the user asked for reduced motion. When we stop, the last frame
  // stays up.
  //
  update() {
    const go =
      this.state === "ready" &&
      !!this.host &&
      this.visible &&
      !document.hidden &&
      !this.reduce.matches;

    if (go === this.running) {
      return;
    }

    if (go) {
      this.running = true;
      this.prev = performance.now();
      this.raf = requestAnimationFrame((t) => this.frame(t));
    } else {
      this.stop();
    }
  }

  stop() {
    this.running = false;
    cancelAnimationFrame(this.raf);
  }

  // Draw a frame, advancing the clock if we are running. We cap the
  // step at 0.1s, so that after a stall the camera carries on from
  // where it was and doesn't jump ahead.
  //
  frame(now) {
    const dt = Math.min((now - this.prev) / 1000, 0.1);
    this.prev = now;

    if (this.running) {
      this.clock += dt;
    }

    place(this.scene.camera, this.shot, this.clock);
    this.scene.render(this.clock);

    if (this.running) {
      this.raf = requestAnimationFrame((t) => this.frame(t));
    }
  }
}

// Place the camera where the shot puts it at t seconds.
//
// This is the website's camera path (see its hero/main.js), and if one
// changes, the other should follow. The camera circles the target at
// the shot's radius and height and sweeps back and forth over part of
// the circle (arc, in degrees from heading). The sweep follows a cosine
// to ease in and out at the ends. Meanwhile the distance drifts a
// little (wobble), and so does the height (bob).
//
function place(camera, shot, t) {
  const { target, radius, height, heading, arc, period } = shot;
  const bob = shot.bob || 0;
  const wobble = shot.wobble || 0;

  const k = 0.5 - 0.5 * Math.cos((t / period) * Math.PI * 2);
  const a = ((heading + arc[0] + (arc[1] - arc[0]) * k) * Math.PI) / 180;
  const r = radius - wobble * Math.sin((t / period) * Math.PI * 4);
  const h = height + bob * Math.sin((t / period) * Math.PI * 2 + 1.3);

  camera.position.set(
    target[0] + r * Math.sin(a),
    h,
    target[2] + r * Math.cos(a)
  );
  camera.lookAt(target[0], target[1], target[2]);
}

// Tangent of half the website's horizontal field of view at 16:9, where
// its vertical one is 38 degrees.
//
const wide = Math.tan((19 * Math.PI) / 180) * (16 / 9);

// Return the vertical field of view, in degrees, for the aspect ratio.
//
// The banner is a wide strip, often three times as wide as it is high.
// With the website's 38 degrees the camera would see far to the sides
// there, and a map's bundle presumably only keeps what the website's
// camera can see, so holes would show. So for anything wider than 16:9
// we keep the website's horizontal field of view and narrow the
// vertical one to match, which shows a strip across the middle of the
// website's picture. Up to 16:9 we use the website's formula.
//
function fov(aspect) {
  if (aspect >= 16 / 9) {
    return (Math.atan(wide / aspect) * 360) / Math.PI;
  }

  return aspect >= 1.4 ? 38 : Math.min(60, 38 * (1.4 / aspect) ** 0.6);
}
