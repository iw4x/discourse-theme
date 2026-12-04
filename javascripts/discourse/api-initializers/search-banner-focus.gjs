// file      : javascripts/discourse/api-initializers/search-banner-focus.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";

// Welcome banner's search field.
//
// Scroll the page with this field focused, and core moves the focus
// up to the header's search once the banner goes under the header.
// We set search_experience to show only an icon there, and so core
// has nowhere to move the focus and calls focus() on the banner field
// again. The browser treats that as any other focus() and scrolls the
// field back into view, which pulls the page up against the scroll.
//
// So the first time this field gets the focus we shadow focus() on
// the element with a version that passes preventScroll. Core's second
// call then leaves the scroll position alone. A click focuses the
// field without calling the method, and so does Tab. In both cases
// the browser still brings the field into view as usual.
//
// Note that the shadow looks the prototype's focus() up on every call
// in place of keeping the original. That way the call still goes
// through our patch in focus-in-view.gjs, which sees preventScroll
// and leaves the page where it is as well.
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
