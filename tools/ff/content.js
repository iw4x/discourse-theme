// file      : tools/ff/content.js
// license   : GNU GPL v3, see accompanying LICENSE.md file

/* global browser, exportFunction */

// Note the page's errors and hand them to ff.py, along with the failed
// requests that background.js noted (see ff.py).
//
// We run before the page's scripts do (the manifest asks for document_start),
// so we see every error that they report to the console. We also see the
// exceptions that they throw and the promises that they leave rejected without
// a handler.
//
const errors = [];

// Return the value as a line of text. Firefox doesn't put an error's
// message into its stack, so an error comes out as its message followed
// by the stack's top frame.
//
const text = (v) =>
  v?.stack ? `${v} at ${v.stack.split("\n")[0]}` : String(v);

// The page's objects reach us through Xray wrappers. We replace the
// console's error() through the wrapper, with a function that we export
// into the page, since the page can't call ours otherwise.
//
const page = window.wrappedJSObject;
const error = page.console.error;

page.console.error = exportFunction(function (...args) {
  errors.push(args.map(text).join(" "));
  return error.apply(this, args);
}, page);

window.addEventListener("error", (e) => {
  errors.push(`${e.message} (${e.filename}:${e.lineno})`);
});

window.addEventListener("unhandledrejection", (e) => {
  errors.push(`unhandled rejection: ${text(e.reason)}`);
});

// Answer ff.py, which runs in the page and so can't reach the extension.
// It dispatches ff:report on the document, and we dispatch ff:reported
// back, with the report as JSON in its detail.
//
document.addEventListener("ff:report", async () => {
  const requests = await browser.runtime.sendMessage("failures");

  document.dispatchEvent(
    new CustomEvent("ff:reported", {
      detail: JSON.stringify({ requests, errors }),
    })
  );
});
