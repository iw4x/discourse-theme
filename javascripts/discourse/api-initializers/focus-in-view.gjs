import { apiInitializer } from "discourse/lib/api";

// Focus in view.
//
// The browser scrolls the element that receives the focus into view
// only when the element is out of view entirely. When the header
// covers part of it, it stays where it is, and the same happens when
// the open composer covers part of it (see the scroll padding in
// focus.scss). So when the focus lands on such an element we scroll it
// to the nearest position where it is in full view. The scroll padding
// keeps that position from falling under the header and the composer.
//
// A script that moves the focus with preventScroll asks for the page
// to stay where it is (see search-banner-focus.gjs), so we leave the
// page alone for that focus. The focusin event does not carry the
// option, so we note it while the call runs, which is when the event
// fires. A handler can move the focus again during that call, so the
// note outlasts any such nested call.
//
export default apiInitializer(() => {
  const covered = (element, cover) => {
    if (!cover || cover.contains(element)) {
      return false;
    }

    const e = element.getBoundingClientRect();
    const c = cover.getBoundingClientRect();

    return c.height > 0 && e.bottom > c.top && e.top < c.bottom;
  };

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
