import { apiInitializer } from "discourse/lib/api";

// Focus source.
//
// The browser counts a text field with the focus as :focus-visible
// however the field got the focus, since the user may type into it
// next. Our ring (see focus.scss) then shows on a field that the user
// clicked, and on one that a script focused after a click, such as the
// username field once its edit button opens it. Whenever the focus
// moves, we note on the page's root element whether a key went down
// after the pointer's last press. The ring on a text field then shows
// only when the keyboard moved the focus there.
//
// Note that we read the source when the focus moves, not when the key
// goes down, so typing into the field that has the focus changes
// nothing until the focus moves again.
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
