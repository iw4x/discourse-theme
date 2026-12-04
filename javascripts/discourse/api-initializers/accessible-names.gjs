// file      : javascripts/discourse/api-initializers/accessible-names.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";
import PostDate from "../components/post-date";
import PostEditsIndicator from "../components/post-edits-indicator";

// Accessible names.
//
// A good number of core's controls reach assistive technology without
// a usable name. Some have none at all, icon buttons mostly. Others
// have a wrong one, such as a translation key that failed to resolve
// ("[en.user_status.edit_status]"), and generic names that say
// nothing about the control ("Filter by: "). WCAG at level A wants
// every control to have a name that says what it does (4.1.2), and so
// we fix them here.
//
// Where core gives us a way in, we use it. For the rest we look the
// elements up after each render and set the attributes ourselves,
// which is crude but seems to hold up as core changes.
//
// For details see:
//
// https://www.w3.org/WAI/WCAG22/Understanding/name-role-value.html
//
export default apiInitializer((api) => {
  // The post's date and edits indicator need a different name (see
  // post-date.gjs and post-edits-indicator.gjs), and core lets us swap
  // the components themselves.
  //
  api.registerValueTransformer("post-meta-data-infos", ({ value: dag }) => {
    dag.replace("date", PostDate);
    dag.replace("edits_indicator", PostEditsIndicator);
  });

  // Controls without a name, and the name that each gets. The topic's
  // admin menu and the footer dropdown on phones are icon buttons, and
  // so are the buttons that scroll the profile tabs. A link that only
  // holds an avatar is named after the profile that it opens. On phones
  // the profile tabs show only an icon, and the name comes from their
  // hidden text.
  //
  // The links in the tracking preferences that show the topics in a
  // state all read "Show topics", and the name adds which ones. The
  // bio's editor has no label element, so it takes its name from the
  // group label above it.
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
    [
      "a[data-user-card]:has(> img.avatar:only-child), " +
        "a[data-user-card]:has(> .avatar-wrapper:only-child)",
      (e) =>
        i18n("user.profile_possessive", { username: e.dataset.userCard }),
    ],
    [
      '.mobile-view .user-navigation a:not([role="button"])',
      (e) => e.textContent.trim(),
    ],
    [
      ".horizontal-overflow-nav__scroll-left",
      () => i18n(themePrefix("scroll_left")),
    ],
    [
      ".horizontal-overflow-nav__scroll-right",
      () => i18n(themePrefix("scroll_right")),
    ],
    ["#edit-avatar", () => i18n("user.change_avatar.title")],
    [
      ".pref-user-status button.pad-left",
      () => i18n("user_status.edit_status"),
    ],
    [
      "a.show-tracking",
      (e) =>
        i18n(
          themePrefix(
            `show_tracking.${new URL(e.href).searchParams.get("state")}`
          ),
          { show: e.textContent.trim() }
        ),
    ],
    [
      ".bio-composer textarea.d-editor-input",
      (e) =>
        e.closest(".control-group")?.querySelector(".control-label")
          ?.textContent.trim() ?? i18n("user.bio"),
    ],
  ];

  // A control that already has a name keeps it, which also leaves
  // alone the ones that core fixes in a later release.
  //
  const name = (root) => {
    for (const [selector, label] of names) {
      for (const e of root.querySelectorAll(selector)) {
        if (!e.hasAttribute("aria-label")) {
          e.setAttribute("aria-label", label(e));
        }
      }
    }
  };

  // Core's dropdowns in the preferences are named "Filter by: ", the
  // name that the filter field inside gets. The ones for the desktop
  // notifications carry the section's label alone. In both cases a
  // screen reader user can't tell the dropdowns apart, and can't hear
  // their values. We name each after its label and add the value that
  // it shows ("Notify when, Always").
  //
  // The label comes from the closest place that has one. In the
  // schedule for do not disturb that is the day's row, and the name
  // says whether the dropdown sets the period's start.
  //
  const filter = i18n("select_kit.filter_by", { name: "" });
  const live = i18n("user.desktop_notifications.label");
  const header = "summary.select-kit-header";

  const dropdown = (e) => {
    const group = e.closest(".control-group");
    const day = e.closest("tr")?.querySelector(".day-label");
    const label = day
      ? i18n(
          themePrefix(
            e.closest(".starts-at") ? "schedule_start" : "schedule_end"
          ),
          { day: day.textContent.trim() }
        )
      : (
          e.closest(".controls")?.querySelector(":scope > label") ??
          group?.querySelector(":scope > label:not(.control-label)") ??
          group?.querySelector(":scope > .control-label")
        )?.textContent.trim();

    return [
      label,
      e.querySelector(".select-kit-selected-name")?.textContent.trim(),
    ]
      .filter(Boolean)
      .join(", ");
  };

  // Names that core sets but that are wrong. The selector matches the
  // broken value, so once we replace it the element no longer matches
  // and we leave it be.
  //
  // The email and device dropdowns in the account preferences get the
  // default name that select-kit uses for its filter, and we name them
  // after the address and the device that each one changes.
  //
  // The color scheme selector's name needs the current mode, which
  // core seems not to pass. We fill in the auto mode, which is at
  // least right for a visitor who never picked one.
  //
  // @@ Perhaps we should read the actual mode from the interface-color
  //    service?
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
    [
      '.pref-user-status [aria-label="[en.user_status.edit_status]"]',
      ["aria-label"],
      () => i18n(themePrefix("edit_status")),
    ],
    [
      `.user-preferences ${header}[aria-label^="${filter}"]`,
      ["aria-label"],
      dropdown,
    ],
    [
      `.desktop-notifications ${header}[aria-label^="${live}, "]`,
      ["aria-label"],
      dropdown,
    ],
    [
      '.email-dropdown summary[aria-label="Select a value to filter"]',
      ["aria-label"],
      (e) =>
        i18n(themePrefix("email_actions"), {
          email: e
            .closest(".row.email")
            .querySelector(".email-first")
            .textContent.trim(),
        }),
    ],
    [
      '.auth-token-dropdown summary[aria-label="Select a value to filter"]',
      ["aria-label"],
      (e) =>
        i18n(themePrefix("device_actions"), {
          device: e
            .closest(".auth-token")
            .querySelector(".auth-token-device")
            .textContent.trim(),
        }),
    ],
  ];

  const repair = (root) => {
    for (const [selector, attributes, label] of broken) {
      for (const e of root.querySelectorAll(selector)) {
        for (const a of attributes) {
          e.setAttribute(a, label(e));
        }
      }
    }
  };

  // The category and tag pickers in the tracking preferences sit
  // under a group label ("Categories") and a row label ("Watched").
  // The picker itself only names its selected items. We point
  // aria-labelledby at both labels and then the picker, so the name
  // reads, say, "Categories, Watched, General". The labels get an id
  // if they have none.
  //
  // The observer below calls us on every change to the page, so we
  // only write the attribute when its value differs.
  //
  const pickers = (root) => {
    for (const s of root.querySelectorAll(
      ".tracking-controls summary.multi-select-header[id]"
    )) {
      const parts = [
        s.closest(".control-group")?.querySelector(":scope > .control-label"),
        s.closest(".tracking-controls")?.querySelector(":scope > label"),
      ];
      const ids = parts.filter(Boolean).map((e, i) => {
        e.id ||= `${s.id}-label-${i}`;
        return e.id;
      });
      const value = [...ids, s.id].join(" ");

      if (s.getAttribute("aria-labelledby") !== value) {
        s.setAttribute("aria-labelledby", value);
      }
    }
  };

  // Core marks a search result's link as a heading. A role on the
  // link replaces its link role, and a screen reader then announces
  // the title as a heading, with nothing to say that it leads
  // anywhere. We move the heading role to the link's parent, so the
  // title is a heading with a link in it.
  //
  const headings = (root) => {
    for (const a of root.querySelectorAll('a.search-link[role="heading"]')) {
      a.parentElement.setAttribute("role", "heading");
      a.parentElement.setAttribute("aria-level", a.getAttribute("aria-level"));
      a.removeAttribute("role");
      a.removeAttribute("aria-level");
    }
  };

  // Core renders these controls whenever it likes, and it resets some
  // names on rerender. So we watch for new elements, and also for
  // changes to aria-label and title. A fixed element no longer matches
  // the selector that picked it, and so the writes that we make here
  // trigger one more round at most, which then finds nothing to do.
  //
  new MutationObserver(() => {
    name(document.body);
    repair(document.body);
    pickers(document.body);
    headings(document.body);
  }).observe(document.body, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ["aria-label", "title"],
  });

  name(document.body);
  repair(document.body);
  pickers(document.body);
  headings(document.body);
});
