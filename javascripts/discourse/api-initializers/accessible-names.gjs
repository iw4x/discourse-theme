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

  // A few names that core does set come out broken because a value
  // that the translation needs is missing. The button that switches
  // between the light and the dark scheme reads "Color mode, currently
  // [missing %{mode} value]" until the user picks a mode, which leaves
  // the default (auto) out. The button with the options for the sidebar
  // categories shows the translation's key where its text belongs. We
  // replace each with the text that it was meant to have.
  //
  // We find these by the broken text itself, so once core fixes them
  // the fix here stops applying. Core also renders these attributes
  // again whenever their values change, which is why we watch the
  // attributes as well.
  //
  const broken = [
    [
      '.interface-color-selector[aria-label*="[missing"]',
      ["aria-label"],
      () =>
        i18n("sidebar.footer.interface_color_selector.aria_label", {
          mode: i18n("sidebar.footer.interface_color_selector.auto"),
        }),
    ],
    [
      '[title="[en.sidebar.sections.more_options.title]"]',
      ["title", "aria-label"],
      () => i18n(themePrefix("more_options")),
    ],
  ];

  const repair = (root) => {
    for (const [selector, attributes, label] of broken) {
      for (const e of root.querySelectorAll(selector)) {
        for (const a of attributes) {
          e.setAttribute(a, label());
        }
      }
    }
  };

  new MutationObserver(() => {
    name(document.body);
    repair(document.body);
  }).observe(document.body, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ["aria-label", "title"],
  });

  name(document.body);
  repair(document.body);
});
