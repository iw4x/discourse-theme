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
  // buttons that show only an icon. On phones the composer's tag field
  // shows only an icon as well. Core renders them without a way to pass
  // a name, so we add one as soon as such a control appears.
  //
  // Note that core never sets the attribute on these controls itself,
  // so a later render leaves our value alone.
  //
  const names = [
    [
      '.fk-d-menu__trigger[data-identifier="topic-admin-menu"]',
      () => i18n("topic_admin_menu"),
    ],
    [
      '.fk-d-menu__trigger[data-identifier="topic-footer-mobile-dropdown"]',
      () => i18n(themePrefix("more_actions")),
    ],
    [
      ".mobile-view .mini-tag-chooser summary.multi-select-header",
      () => i18n("tagging.tags"),
    ],
  ];

  const name = (root) => {
    for (const [selector, label] of names) {
      for (const e of root.querySelectorAll(selector)) {
        if (!e.hasAttribute("aria-label")) {
          e.setAttribute("aria-label", label());
        }
      }
    }
  };

  new MutationObserver(() => name(document.body)).observe(document.body, {
    childList: true,
    subtree: true,
  });

  name(document.body);
});
