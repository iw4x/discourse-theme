import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";
import PostDate from "../components/post-date";
import PostEditsIndicator from "../components/post-edits-indicator";

// Accessible names.
//
// Core leaves a few controls without a name that assistive technology
// can announce (WCAG 4.1.2). It also names a few others with text that
// differs from what they show, which leaves people who use speech
// input nothing to say for them (WCAG 2.5.3). We fix those here.
//
export default apiInitializer((api) => {
  // The post date and the edit history button sit in the post header,
  // which core builds from a list of components that themes may change.
  // We replace the two with variants that only change the name (see
  // post-date.gjs and post-edits-indicator.gjs).
  //
  api.registerValueTransformer("post-meta-data-infos", ({ value: dag }) => {
    dag.replace("date", PostDate);
    dag.replace("edits_indicator", PostEditsIndicator);
  });

  // The menu that holds the staff actions for a topic (the wrench) and
  // the menu with the remaining topic actions on phones open from
  // buttons that show only an icon. Core renders them without a way to
  // pass a name, so we add one as soon as such a button appears.
  //
  // Note that core never sets the attribute itself, so a later render
  // leaves our value alone.
  //
  const names = {
    "topic-admin-menu": () => i18n("topic_admin_menu"),
    "topic-footer-mobile-dropdown": () => i18n(themePrefix("more_actions")),
  };

  const selector = Object.keys(names)
    .map((id) => `.fk-d-menu__trigger[data-identifier="${id}"]`)
    .join(", ");

  const name = (root) => {
    for (const b of root.querySelectorAll(selector)) {
      if (!b.hasAttribute("aria-label")) {
        b.setAttribute("aria-label", names[b.dataset.identifier]());
      }
    }
  };

  new MutationObserver(() => name(document.body)).observe(document.body, {
    childList: true,
    subtree: true,
  });

  name(document.body);
});
