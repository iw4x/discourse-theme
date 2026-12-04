// file      : javascripts/discourse/api-initializers/focus-source.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";

// Focus source.
//
// The browser matches :focus-visible on a text field however the
// focus got there, presumably on the theory that the user is about to
// type. For our ring (see focus.scss) that is wrong after a click, so
// we keep track of which kind of input came last. Key presses and
// pointer presses are both caught in the capture phase, ahead of any
// handler that might stop them. When the focus moves, we copy the
// last one to data-focus-source on the root element, where focus.scss
// reads it.
//
// Note that the source is only copied on focusin. Typing into a field
// that the user clicked into leaves it at pointer, so the ring does
// not appear halfway through a word. It changes with the next move.
//
// Why only write when the value differs? Every write to a data
// attribute on the root element makes the browser recheck the styles
// that depend on it, and focusin fires a lot.
//
export default apiInitializer(() => {
  const root = document.documentElement;
  let source = "";

  document.addEventListener(
    "keydown",
    () => {
      source = "keyboard";
    },
    true
  );

  document.addEventListener(
    "pointerdown",
    () => {
      source = "pointer";
    },
    true
  );

  document.addEventListener(
    "focusin",
    () => {
      if (root.dataset.focusSource !== source) {
        root.dataset.focusSource = source;
      }
    },
    true
  );
});
