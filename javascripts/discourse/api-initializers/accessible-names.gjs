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

  // Core renders a number of controls without a name that assistive
  // technology can announce, and without a way to pass one:
  //
  // The menu that holds the staff actions for a topic (the wrench) and
  // the menu with the remaining topic actions on phones open from
  // buttons that show only an icon. On phones the composer's tag field
  // shows only an icon as well.
  //
  // Links that show only a user's avatar (in search results and in the
  // activity on a profile) leave the image without a text alternative.
  // We name them the same way as the link on a post author's name.
  //
  // On phones a profile's tabs show only their icons and hide their
  // text, which also hides it from assistive technology. We name each
  // tab with that text.
  //
  // The arrows that scroll a row of tabs sideways, and the buttons that
  // edit the avatar and the status in the preferences, show only an
  // icon.
  //
  // The field for the user's bio in the preferences sits under a
  // heading (About me) that is not tied to it. We name the field with
  // the heading's text.
  //
  // On the tracking tab each kind of category (watched, for example)
  // has a link that lists its topics, and every such link reads Show
  // (in our wording Show topics), which says nothing out of context
  // (WCAG 2.4.9). We name each with its text followed by the categories
  // that it lists.
  //
  // We add a name as soon as such a control appears. Note that core
  // never sets the attribute on these controls itself, so a later
  // render leaves our value alone.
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

  const name = (root) => {
    for (const [selector, label] of names) {
      for (const e of root.querySelectorAll(selector)) {
        if (!e.hasAttribute("aria-label")) {
          e.setAttribute("aria-label", label(e));
        }
      }
    }
  };

  // The dropdowns in the preferences are named "Filter by:" followed by
  // the current value, which leaves out the label that they show next
  // to them (WCAG 2.5.3). We name each with its label and its value.
  // Core ties no label to the dropdown, so we take the label in the
  // dropdown's controls. Where there is none, we take the group's
  // label, and we prefer a plain label to the group's heading, since
  // the push notifications group shows the plain one (see
  // preferences.scss). That dropdown is named after the group's heading
  // (Live notifications) instead, which we replace the same way. In the
  // notification schedule the label is the day's name on the dropdown's
  // row. We add start to it for the first dropdown and end for the
  // second.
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

  // A few names that core does set come out broken because a value
  // that the translation needs is missing. The button that switches
  // between the light and the dark scheme reads "Color mode, currently
  // [missing %{mode} value]" until the user picks a mode, which leaves
  // the default (auto) out. The button with the options for the sidebar
  // categories shows the translation's key where its text belongs. The
  // button that edits the status in the preferences carries such a key
  // as its name. We replace each with the text that it was meant to
  // have. The menus with the actions for a recently used device and for
  // an email address are named "Select a value to filter", which says
  // nothing about what they act on (WCAG 2.4.6). We name each after its
  // device and its address instead.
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

  // The fields that pick the categories and the tags on the tracking
  // tab have no name, so with nothing picked they announce nothing
  // (WCAG 4.1.2). Their names come from the content, which lists what
  // is picked. We tie each field to the group's label (Categories) and
  // the row's label (Watched) and keep the content after them, so that
  // the name says what the field is and then what it holds.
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

  // Core marks the title of each search result as a heading by giving
  // its link the role of one. A link cannot take that role, so it stays
  // a link and the result has no heading. We move the role to the
  // element that holds the link.
  //
  const headings = (root) => {
    for (const a of root.querySelectorAll('a.search-link[role="heading"]')) {
      a.parentElement.setAttribute("role", "heading");
      a.parentElement.setAttribute("aria-level", a.getAttribute("aria-level"));
      a.removeAttribute("role");
      a.removeAttribute("aria-level");
    }
  };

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
