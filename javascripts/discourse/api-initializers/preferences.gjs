import { apiInitializer } from "discourse/lib/api";
import getURL from "discourse/lib/get-url";
import { i18n } from "discourse-i18n";

// Preferences.
//
// Core lists the settings on each tab as one run of groups. Each group
// is named by a label, but nothing says which groups belong together.
// We split the run into sections and open each with a heading and a
// line that says what the section holds (WCAG 2.4.10). The page then
// reads as a few short lists and a reader who uses headings to move
// around can jump between them. The tab's name goes above the sections
// as the page's heading, since core gives the page none. The styles
// that draw each section as a panel are in preferences.scss.
//
// We insert each heading before its section's first group and leave
// core's elements where they are, so the page is still read in the
// markup's order. Since some groups only show when the site enables
// them (the linked accounts, for example), a section starts at its
// first group that is present. We tell the tabs apart by their groups
// as well. The route changes before core renders the new tab, so for a
// moment it would name a tab whose groups are not there yet.
//
// Where core shows a bare button, we put a line next to it that says
// what the button does, so that the row reads like the others. Where
// core already has such a line, the row repeats it and we hide core's
// copy, so that core still decides when the line shows.
//
// On the account tab the profile picture opens the page, in a card
// that also shows the user's name and links to the profile. Core
// renders the picture's group after the username, inside a block that
// it may render again, so moving that group to the top could confuse
// it. We build the card from our elements instead and hide core's
// group. The card's button presses core's button, so the picture is
// still changed through core's dialog.
//
// Core shows the username as text with a button that switches to a
// field for a new name. We switch to the field right away and keep it
// there, so the username reads as an input that the user can change in
// place. Core's buttons that save and cancel the new name stay hidden
// until the name differs from the current one, and canceling puts the
// current name back. While the field shows, core leaves out the line
// that says how others can mention the user and ties no label to the
// field. We add both.
//
// Core also shows only an icon on the button that edits the status. We
// give it a label (WCAG 2.4.4 and 2.5.3).
//
export default apiInitializer((api) => {
  // Each tab lists its sections and each section the rows that it
  // holds, by a selector that matches the row among the form's
  // children. Most rows are core's groups, which carry a class that
  // names them, but the featured topic's group is only known by its
  // button. On the emails tab core puts every setting in one group, so
  // there the rows are the group's controls, and the first group on the
  // notifications tab holds two settings the same way. Plugins add
  // their settings to the notifications tab inside an outlet, which we
  // reach through the outlet's wrapper. A section whose heading says
  // enough is marked to go without a description.
  //
  const email = ".control-group.pref-email-settings > .controls";
  const messages = "#user-email-messages-level";
  const replies = "#user-email-level";
  const previous = `.select-kit:not(${messages}, ${replies})`;
  const outlet = "span:has(> .user-preferences-notifications-outlet)";
  const tracking = ".user-preferences__tracking-categories-tags-wrapper > div";
  const other = ".control-group.other";

  const tabs = {
    account: [
      ["identity", [".control-group.pref-username"]],
      ["sign_in", [".control-group.pref-email"]],
      ["linked_accounts", [".control-group.pref-associated-accounts"]],
      [
        "shown_with_name",
        [
          ".control-group.pref-title",
          ".control-group.pref-user-status",
          ".control-group.pref-primary-group",
        ],
      ],
    ],
    security: [
      ["password", [".control-group.pref-password"]],
      ["passkeys", [".control-group.pref-passkeys"]],
      ["second_factor", [".control-group.pref-second-factor"]],
      ["devices", [".control-group.pref-auth-tokens"]],
    ],
    profile: [
      [
        "visibility",
        [".control-group.user-hide-profile"],
        { described: false },
      ],
      [
        "about",
        [
          ".control-group.pref-bio",
          ".control-group.pref-timezone",
          ".control-group.pref-location",
          ".control-group.pref-website",
        ],
      ],
      ["images", [".control-group.pref-profile-bg"], { described: false }],
      ["featured", [".control-group:has(.feature-topic-on-profile-btn)"]],
    ],
    emails: [
      [
        "when",
        [`${email}:has(> ${messages})`, `${email}:has(> ${replies})`],
        { described: false },
      ],
      [
        "include",
        [`${email}:has(> ${previous})`, `${email}:has(> .checkbox-label)`],
        { described: false },
      ],
    ],
    tracking: [
      [
        "topics",
        [
          ".user-preferences__tracking-topics-wrapper > " +
            ".user-preferences_tracking-topics-controls > .controls",
        ],
        { described: false },
      ],
      [
        "categories",
        [`${tracking} > .control-group.category-notifications > .controls`],
        { described: false },
      ],
      [
        "tags",
        [`${tracking} > .control-group.tag-notifications > .controls`],
        { described: false },
      ],
    ],
    users: [
      ["ignored", [".control-group.user-ignore"]],
      ["muted", [".control-group.user-mute"]],
      ["messages", [".control-group.private-messages"], { described: false }],
    ],
    interface: [
      [
        "appearance",
        [".control-group.color-scheme", ".control-group.text-size"],
        { described: false },
      ],
      [
        "language",
        [".control-group.pref-locale", ".control-group.home"],
        { described: false },
      ],
      [
        "reading",
        [`${other} > .controls.pref-external-links`],
        { described: false },
      ],
      [
        "bookmarks",
        [
          `${other} > .controls.pref-bookmark-after-notification`,
          `${other} > .controls.pref-new-user-tips`,
        ],
        { described: false },
      ],
    ],
    navigation: [
      ["lists", [".control-group.preferences-navigation-menu-navigation"]],
    ],
    notifications: [
      [
        "activity",
        [".control-group.notifications > .controls"],
        { described: false },
      ],
      ["live", [".control-group.desktop-notifications"]],
      [
        "upcoming",
        [".control-group.upcoming-changes"],
        { described: false },
      ],
      [
        "schedule",
        [".control-group.notification-schedule"],
        { described: false },
      ],
      [
        "other",
        [
          `${outlet} > .remind-assigns-frequency > div > .controls`,
          `${outlet} > .control-group.solved-notifications`,
        ],
        { described: false },
      ],
    ],
  };

  const user = () => api.container.lookup("controller:user")?.model;

  // Each row names the controls that hold the button, then the row's
  // title, then its description. A line whose text comes out empty is
  // left out.
  //
  const rows = [
    [
      ".pref-password > .controls:has(#change-password-button)",
      () => i18n(themePrefix("preferences.security.password.reset")),
      () =>
        user()?.email
          ? i18n(themePrefix("preferences.security.password.reset_to"), {
              email: user().email,
            })
          : "",
    ],
    [
      ".pref-password > .controls:has(#remove-password-link)",
      () => i18n(themePrefix("preferences.security.password.remove")),
      (form) =>
        form
          .querySelector(".pref-password > .instructions")
          ?.textContent.trim() ?? "",
    ],
    [
      ".pref-passkeys__add",
      (form) =>
        form.querySelector(".pref-passkeys__rows > *")
          ? ""
          : i18n(themePrefix("preferences.security.passkeys.none")),
      () => "",
    ],
    [
      ".control-group > div:has(> .feature-topic-on-profile-btn)",
      () => "",
      () =>
        user()?.featured_topic
          ? ""
          : i18n(themePrefix("preferences.profile.featured.none")),
    ],
    [
      ".pref-second-factor > .controls",
      () =>
        i18n(
          themePrefix(
            user()?.second_factor_enabled
              ? "preferences.security.second_factor.on"
              : "preferences.security.second_factor.off"
          )
        ),
      () =>
        i18n(
          themePrefix(
            user()?.second_factor_enabled
              ? "preferences.security.second_factor.on_description"
              : "preferences.security.second_factor.off_description"
          )
        ),
    ],
  ];

  // Some settings come without a line that says what they do, and core
  // offers no way to add one. Each hint names the element that it goes
  // after, the control that it describes and the key that names it. A
  // hint that serves several rows works its key out from the row. The
  // text is ours by default, and a hint whose text quotes a value from
  // the site's settings names that value too. On the tracking tab and
  // on the users tab core has the line for some rows but puts it after
  // the row, where it cannot sit between the label and the control. For
  // those rows the hint copies core's line and core's copy is hidden
  // (see preferences.scss).
  //
  const settings = () => api.container.lookup("service:site-settings");

  const ours = (key, values) => (anchor, tab) =>
    i18n(themePrefix(`preferences.${tab}.hints.${key}`), values?.());

  const instructions = (anchor) => {
    const next = anchor.parentElement.nextElementSibling;

    return next?.matches(".instructions") ? next.textContent.trim() : "";
  };

  const hints = [
    [".user-hide-profile .checkbox-label", "input", "hide_profile"],
    [".pref-bio > .control-label", "textarea", "bio"],
    [".pref-location > .control-label", "input", "location"],
    [`${email} > label:has(+ ${messages})`, "summary", "messages"],
    [
      `${email} > label:has(+ ${replies})`,
      "summary",
      "replies",
      ours("replies", () => ({
        count: settings()?.email_time_window_mins ?? 10,
      })),
    ],
    [`${email} > label:has(+ ${previous})`, "summary", "previous_replies"],
    [".notification-schedule .checkbox-label", "input", "schedule"],
    [".solved-notifications .checkbox-label", "input", "solved"],
    [
      ".tracking-controls > label",
      "summary",
      (anchor) =>
        anchor.parentElement.className.match(/tracking-controls__(\S+)/)?.[1],
      instructions,
    ],
    [".color-scheme > .control-label", "summary", "color_mode"],
    [".pref-link-to-filtered-list .checkbox-label", "input", "filtered"],
    [".pref-show-count-new-items .checkbox-label", "input", "count"],
    [".control-group.home > .control-label", "summary", "home"],
    [".pref-send-shortcut > label", "summary", "send_shortcut"],
    [
      ".user-allow-pm > .tracking-controls > label",
      "summary",
      "allowed",
      instructions,
    ],
  ];

  // Core shows the field that picks the members who may message the
  // user without a label. We give the field one, in the place where a
  // row's label stands. The field takes its name from it as well (see
  // accessible-names.gjs).
  //
  const captions = [
    [
      ".user-allow-pm > .tracking-controls",
      () => i18n("user.allowed_pm_users"),
    ],
  ];

  // A field whose value takes a set form shows that form until the
  // user types.
  //
  const placeholders = [["#edit-website", "https://"]];

  const labels = [
    [
      ".pref-user-status .controls .btn",
      () => i18n(themePrefix("edit_status")),
    ],
  ];

  const element = (tab, tag, className, text) => {
    const e = document.createElement(tag);

    e.className = className;
    e.dataset.preferences = tab;

    if (text) {
      e.textContent = text;
    }

    return e;
  };

  const heading = (tab, key, described) => {
    const section = element(tab, "div", "preferences-section");

    section.dataset.section = key;
    section.append(
      element(
        tab,
        "h2",
        "",
        i18n(themePrefix(`preferences.${tab}.${key}.title`))
      )
    );

    if (described) {
      section.append(
        element(
          tab,
          "p",
          "",
          i18n(themePrefix(`preferences.${tab}.${key}.description`))
        )
      );
    }

    return section;
  };

  const title = (tab) => {
    const header = element(tab, "div", "preferences-title");

    header.append(
      element(tab, "h1", "", i18n(themePrefix(`preferences.${tab}.title`))),
      element(
        tab,
        "p",
        "",
        i18n(themePrefix(`preferences.${tab}.description`))
      )
    );
    return header;
  };

  const profile = () => {
    const card = element("account", "div", "preferences-profile");
    const avatar = element("account", "img", "avatar");
    const names = element("account", "div", "preferences-profile__names");
    const actions = element("account", "div", "preferences-profile__actions");
    const change = element(
      "account",
      "button",
      "btn btn-default preferences-profile__change",
      i18n(themePrefix("change_picture"))
    );
    const view = element(
      "account",
      "a",
      "btn btn-default preferences-profile__view",
      i18n(themePrefix("view_profile"))
    );

    avatar.alt = "";
    avatar.width = 96;
    avatar.height = 96;
    change.type = "button";
    change.addEventListener("click", () =>
      document.querySelector("#edit-avatar")?.click()
    );

    names.append(
      element("account", "p", "preferences-profile__name"),
      element("account", "p", "preferences-profile__meta")
    );
    actions.append(change, view);
    card.append(avatar, names, actions);
    return card;
  };

  // Setting an element's text replaces its child nodes even when the
  // text stays the same, which our observer would see as a change. So
  // we only write values that differ.
  //
  const set = (e, property, value) => {
    if (e[property] !== value) {
      e[property] = value;
    }
  };

  const username = (form) =>
    user()?.username ??
    form
      ?.querySelector(".username-preference__current-username")
      ?.textContent.trim() ??
    "";

  const sync = (form, card) => {
    const image = form.querySelector(".pref-avatar img.avatar");

    if (image) {
      set(card.querySelector(".avatar"), "src", image.src);
    }

    set(
      card.querySelector(".preferences-profile__name"),
      "textContent",
      user()?.name || username(form)
    );
    set(
      card.querySelector(".preferences-profile__meta"),
      "textContent",
      [`@${username(form)}`, user()?.title].filter(Boolean).join(" · ")
    );
    set(
      card.querySelector(".preferences-profile__view"),
      "href",
      new URL(
        getURL(
          `/u/${encodeURIComponent(username(form).toLowerCase())}/summary`
        ),
        location.origin
      ).href
    );
    card.querySelector(".preferences-profile__change").hidden =
      !form.querySelector("#edit-avatar");
  };

  const account = (form) => {
    if (!form.querySelector(":scope > .preferences-profile")) {
      form.querySelector(":scope > .preferences-title").after(profile());
    }

    sync(form, form.querySelector(":scope > .preferences-profile"));

    // The username shows as a field that is ready for a new name.
    //
    const group = form.querySelector(":scope > .pref-username");
    const edit = group?.querySelector(".username-preference__edit-username");
    const input = group?.querySelector(".username-preference__input");

    // The button toggles the editing state and core only renders the
    // field on its next pass. Until then our observer can call us more
    // than once, since the elements that we insert count as changes
    // too, and a second click would switch the state back. So we click
    // each button once. After a cancel core renders a new button, which
    // gets its click in turn.
    //
    if (edit && !clicked.has(edit)) {
      clicked.add(edit);
      group.classList.remove("is-changed");
      edit.click();
    }

    if (group && !group.querySelector(":scope > .preferences-username-hint")) {
      const hint = element(
        "account",
        "div",
        "instructions preferences-username-hint",
        i18n("user.username.short_instructions", { username: username(form) })
      );

      hint.id = "preferences-username-hint";
      group.append(hint);
    }

    if (input && !input.hasAttribute("aria-label")) {
      input.setAttribute(
        "aria-label",
        group.querySelector(":scope > .control-label").textContent.trim()
      );
      input.setAttribute("aria-describedby", "preferences-username-hint");

      if (refocus) {
        refocus = false;
        input.focus();
      }
    }
  };

  const update = () => {
    const form = document.querySelector(".user-preferences .form-vertical");
    const tab =
      form &&
      Object.keys(tabs).find((t) =>
        tabs[t].some(([, groups]) =>
          groups.some((g) => form.querySelector(`:scope > ${g}`))
        )
      );

    // Core clears a tab's groups when the user moves to another tab,
    // but whatever we put before the first group lies outside what it
    // clears. We remove our elements ourselves once their tab's groups
    // are gone.
    //
    for (const e of document.querySelectorAll("[data-preferences]")) {
      if (!form?.contains(e) || e.dataset.preferences !== tab) {
        e.remove();
      }
    }

    if (!form) {
      return;
    }

    form.classList.toggle("preferences-panels", Boolean(tab));

    if (!tab) {
      delete form.dataset.preferencesTab;
      return;
    }

    form.dataset.preferencesTab = tab;

    if (!form.querySelector(":scope > .preferences-title")) {
      form.prepend(title(tab));
    }

    for (const [key, groups, { described = true } = {}] of tabs[tab]) {
      const first = groups
        .map((g) => form.querySelector(`:scope > ${g}`))
        .find(Boolean);

      if (
        first &&
        !first.previousElementSibling?.matches(`[data-section="${key}"]`)
      ) {
        form.querySelector(`[data-section="${key}"]`)?.remove();
        first.before(heading(tab, key, described));
      }
    }

    for (const [selector, rowTitle, rowDescription] of rows) {
      for (const controls of form.querySelectorAll(selector)) {
        let text = controls.querySelector(":scope > .preferences-row");

        if (!text) {
          text = element(tab, "div", "preferences-row");
          text.append(
            element(tab, "p", "preferences-row__title"),
            element(tab, "p", "preferences-row__description")
          );
          controls.prepend(text);
        }

        set(text.firstChild, "textContent", rowTitle(form));
        set(text.lastChild, "textContent", rowDescription(form));
      }
    }

    for (const [selector, text] of captions) {
      for (const controls of form.querySelectorAll(selector)) {
        let caption = controls.querySelector(":scope > .preferences-caption");

        if (!caption) {
          caption = element(tab, "label", "preferences-caption");
          controls.prepend(caption);
        }

        set(caption, "textContent", text());
      }
    }

    for (const [selector, control, name, text] of hints) {
      for (const anchor of form.querySelectorAll(selector)) {
        const key = typeof name === "function" ? name(anchor) : name;
        const content = key ? (text ?? ours(key))(anchor, tab) : "";
        const id = `preferences-hint-${key}`;

        if (!content) {
          continue;
        }

        let hint = anchor.nextElementSibling;

        if (!hint?.matches(`#${id}`)) {
          hint = element(tab, "div", "instructions preferences-hint");
          hint.id = id;
          anchor.after(hint);
        }

        set(hint, "textContent", content);

        // The control can render after its label (the bio's editor
        // does), so we tie the hint to it on whichever pass finds it.
        //
        const target = anchor
          .closest(".controls, .control-group")
          .querySelector(control);
        const ids =
          target?.getAttribute("aria-describedby")?.split(" ") ?? [];

        if (target && !ids.includes(id)) {
          target.setAttribute("aria-describedby", [...ids, id].join(" "));
        }
      }
    }

    for (const [selector, text] of placeholders) {
      const input = form.querySelector(selector);

      if (input && !input.placeholder) {
        input.placeholder = text;
      }
    }

    if (tab === "account") {
      account(form);
    }

    // Core renders these buttons with the icon alone and marks them as
    // such (no-text). We drop the mark so that they take the padding of
    // a button with text.
    //
    for (const [selector, label] of labels) {
      for (const b of form.querySelectorAll(selector)) {
        if (!b.querySelector(".d-button-label")) {
          b.append(element(tab, "span", "d-button-label", label()));
          b.classList.remove("no-text");
        }
      }
    }
  };

  // We show the buttons that save and cancel a new username only once
  // the field holds a name that differs from the current one.
  //
  document.addEventListener("input", (e) => {
    if (e.target.matches?.(".pref-username .username-preference__input")) {
      e.target
        .closest(".pref-username")
        .classList.toggle(
          "is-changed",
          e.target.value !== username(e.target.closest("form.form-vertical"))
        );
    }
  });

  // Canceling makes core leave the editing state, which removes the
  // button that had the focus. We return the focus to the field once
  // the field is back.
  //
  let refocus = false;
  const clicked = new WeakSet();

  const cancel =
    ".pref-username .form-horizontal .btn:not(.username-preference__submit)";

  document.addEventListener(
    "click",
    (e) => {
      if (e.target.closest?.(cancel)) {
        refocus = true;
      }
    },
    true
  );

  new MutationObserver(update).observe(document.body, {
    childList: true,
    subtree: true,
  });

  update();

  // The calendar tab offers links that keep a calendar app in step
  // with the user's events. The forum runs no events, so the tab has
  // nothing to offer but its description. We hide the tab (see
  // preferences.scss) and send whoever opens its address to the
  // account tab.
  //
  api.onPageChange((url) => {
    const calendar = /\/preferences\/calendar-subscriptions\/?(?=[?#]|$)/;

    if (calendar.test(url)) {
      api.container
        .lookup("service:router")
        .replaceWith(url.replace(calendar, "/preferences/account"));
    }
  });
});
