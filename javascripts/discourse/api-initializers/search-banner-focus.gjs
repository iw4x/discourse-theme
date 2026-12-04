import { apiInitializer } from "discourse/lib/api";

// Search field in the welcome banner.
//
// When the banner scrolls out of view core moves the focus from the
// banner's search field to the one in the header. With the header's
// search set to an icon (the search_experience setting) there is no
// field there, so core focuses the banner's field again. The browser
// then scrolls that field back into view, and the page jumps to its top
// as soon as the user scrolls down with the field focused.
//
// We note where the page was when the field lost the focus to nothing
// and, if it gets the focus back right away, put the page back there.
// Note that we only undo this refocus. When the user moves the focus to
// the field, the browser still scrolls it into view.
//
const id = "welcome-banner-search-input";

export default apiInitializer(() => {
  let left = null;

  document.addEventListener(
    "focusout",
    (e) => {
      if (e.target.id === id && !e.relatedTarget) {
        left = { x: scrollX, y: scrollY, time: performance.now() };
      }
    },
    true
  );

  document.addEventListener(
    "focusin",
    (e) => {
      if (e.target.id !== id || !left) {
        return;
      }

      const { x, y, time } = left;
      left = null;

      if (performance.now() - time > 500) {
        return;
      }

      // The browser may scroll during the focus and also once it lays
      // out the next frame, so we restore the position after each.
      //
      const restore = () => window.scrollTo(x, y);

      restore();
      requestAnimationFrame(restore);
    },
    true
  );
});
