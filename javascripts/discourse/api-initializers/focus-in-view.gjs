// file      : javascripts/discourse/api-initializers/focus-in-view.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";

// Focus in view.
//
// WCAG at level AAA wants the element with the focus fully in view
// (2.4.12), and the header and the open composer both stay on screen
// while the page scrolls under them. For an element outside the view
// the scroll padding in focus.scss is enough, since the browser scrolls
// the element in and stops clear of both. An element that is already
// partly in view, however, stays where it is, at least in the browsers
// that we tried, and it can then sit half under the header.
//
// So when the focus lands on an element that the header covers, and
// likewise the composer, we scroll it into view ourselves. With the
// scroll padding in place the nearest position is the one just clear
// of the bar.
//
export default apiInitializer(() => {
  // An element inside the header (its search, say) can't be covered by
  // it. A cover with no height is closed.
  //
  const covered = (element, cover) => {
    if (!cover || cover.contains(element)) {
      return false;
    }

    const e = element.getBoundingClientRect();
    const c = cover.getBoundingClientRect();

    return c.height > 0 && e.bottom > c.top && e.top < c.bottom;
  };

  // Code that calls focus() with preventScroll asks for the page to
  // stay put (search-banner-focus.gjs relies on this). The focusin
  // event carries no trace of that option, so we wrap focus() and note
  // it while the call runs.
  //
  // The flag has to survive nesting. A focusin handler can call
  // focus() on another element (core's dialog holder does this), and
  // that inner call returning must not clear the outer one's flag.
  // Hence each call restores what it found.
  //
  const focus = HTMLElement.prototype.focus;
  let still = false;

  HTMLElement.prototype.focus = function (options) {
    const outer = still;

    still = outer || Boolean(options?.preventScroll);

    const r = focus.call(this, options);

    still = outer;
    return r;
  };

  document.addEventListener("focusin", (event) => {
    const element = event.target;

    if (still) {
      return;
    }

    if (
      covered(element, document.querySelector(".d-header")) ||
      covered(element, document.getElementById("reply-control"))
    ) {
      element.scrollIntoView({ block: "nearest", inline: "nearest" });
    }
  });
});
