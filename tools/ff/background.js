// file      : tools/ff/background.js
// license   : GNU GPL v3, see accompanying LICENSE.md file

/* global browser, config */

// The extension that ff.py installs into its browser (see ff.py).
//
// The browser's profile is fresh, without a session on the forum. So we
// sign each request to the forum in with the admin API key, which
// Discourse accepts for pages as well as for its JSON, and we send each
// page to the preview theme, if ff.py uploaded one. We also note the
// requests that fail, for ff.py to report.
//
// The configuration (origin, user, key, theme) is in config.js, which
// ff.py writes next to this file for each run.
//
const pattern = { urls: [`${config.origin}/*`] };

// Add the key to the request.
//
// Once the page has a user, core's scripts mark their requests with
// Discourse-Logged-In. Core takes that header without a session cookie to mean
// that the session has expired, and it answers with Discourse-Logged-Out even
// when the key has signed the request in (see DefaultCurrentUserProvider). The
// scripts then throw the response away, and the page breaks in odd places,
// with an error dialog on top. So we take the header out, and the key alone
// decides who the user is.
//
browser.webRequest.onBeforeSendHeaders.addListener(
  (details) => {
    const headers = details.requestHeaders.filter(
      (h) => !/^(api-key|api-username|discourse-logged-in)$/i.test(h.name)
    );

    headers.push({ name: "Api-Key", value: config.key });
    headers.push({ name: "Api-Username", value: config.user });

    return { requestHeaders: headers };
  },
  pattern,
  ["blocking", "requestHeaders"]
);

// Redirect each page that the browser loads from the forum to the same
// page with the preview parameter.
//
// Discourse picks the theme when it serves the page, which then loads the
// theme's stylesheets and scripts, so only the page itself needs the
// parameter. We could add it to the URL that ff.py opens and leave it at
// that, but then a link that the user follows in a --view window would
// load the live theme.
//
// Note that this also covers the first page, which is how the URL that
// ff.py opens gets the parameter.
//
if (config.theme) {
  browser.webRequest.onBeforeRequest.addListener(
    (details) => {
      const url = new URL(details.url);

      if (url.searchParams.get("preview_theme_id") === String(config.theme)) {
        return {};
      }

      url.searchParams.set("preview_theme_id", String(config.theme));
      return { redirectUrl: url.href };
    },
    { ...pattern, types: ["main_frame"] },
    ["blocking"]
  );
}

// Note the requests to the forum that fail, and hand the list over when
// the page asks for it (see content.js).
//
// We skip two kinds. A request that the page cancels, say as it leaves,
// ends with NS_BINDING_ABORTED, which is normal. And the forum sits
// behind Cloudflare, which keeps its analytics beacons under /cdn-cgi/.
// These fail now and then for reasons that we can't see, and they aren't
// the forum's anyway.
//
const failures = [];

const note = (details, what) => {
  if (new URL(details.url).pathname.startsWith("/cdn-cgi/")) {
    return;
  }

  failures.push(`${details.method} ${details.url}: ${what}`);
};

browser.webRequest.onCompleted.addListener((details) => {
  if (details.statusCode >= 400) {
    note(details, details.statusCode);
  }
}, pattern);

browser.webRequest.onErrorOccurred.addListener((details) => {
  if (details.error !== "NS_BINDING_ABORTED") {
    note(details, details.error);
  }
}, pattern);

browser.runtime.onMessage.addListener((msg) =>
  msg === "failures" ? Promise.resolve(failures) : undefined
);
