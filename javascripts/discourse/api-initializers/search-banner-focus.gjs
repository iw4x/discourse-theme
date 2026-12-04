import { apiInitializer } from "discourse/lib/api";

// Search field in the welcome banner.
//
// When the banner scrolls under the header core moves the focus from
// the banner's search field to the one in the header. With the header's
// search set to an icon (the search_experience setting) there is no
// field there, so core calls the banner field's focus() again. The
// browser then scrolls the field back into view, and the page jumps up
// while the user scrolls down with the field focused.
//
// Once the field has had the focus, we give it a focus() that never
// scrolls, so that core's refocus leaves the page where it is. Note
// that the user moves the focus without this method (a click, a Tab),
// so the browser still scrolls the field into view then. We look the
// prototype's focus() up on each call, so that the call goes through
// the one that keeps the focus in view (see focus-in-view.gjs), which
// then lets the page stay as well.
//
const id = "welcome-banner-search-input";

export default apiInitializer(() => {
  document.addEventListener(
    "focusin",
    (e) => {
      const field = e.target;

      if (field.id === id && !Object.hasOwn(field, "focus")) {
        field.focus = (options) =>
          HTMLElement.prototype.focus.call(field, {
            ...options,
            preventScroll: true,
          });
      }
    },
    true
  );
});
