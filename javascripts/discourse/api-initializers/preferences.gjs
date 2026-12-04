// file      : javascripts/discourse/api-initializers/preferences.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";
import getURL from "discourse/lib/get-url";
import { i18n } from "discourse-i18n";

// Preferences.
//
// Core renders each preferences tab as one long column of control
// groups, some with a label and some with none, and with little to
// say how they relate. We split each tab into titled sections and
// add the hints and row text that core leaves out. The tab also gets
// a title with a short description. WCAG at level AAA asks for
// headings that organize the content (2.4.10), and at level A for the
// relations that the layout shows to be there in the markup as well
// (1.3.1).
//
// Could we do this through outlets? Core offers them for only a few
// of these spots, so we work on the rendered page. A mutation
// observer runs update() after every render, which finds the tab from
// the groups that are on the page and adds whatever is missing. Every
// element that we add carries the tab's name in data-preferences, so
// that the next tab (core reuses the form) can drop what belongs to
// the last one.
//
// Note that core rerenders some parts while the user works in a tab,
// and our additions have to survive that. So update() never assumes
// that what it added last time is still in place, and only writes
// what differs (see set()).
//
// For details see:
//
// https://www.w3.org/WAI/WCAG22/Understanding/section-headings.html
// https://www.w3.org/WAI/WCAG22/Understanding/info-and-relationships.html
//
export default apiInitializer((api) => {
  // Selectors that the tables below share. The email settings are
  // three dropdowns in the same kind of group, and only the first two
  // have an id. Plugins render their notification settings into an
  // outlet, and we reach them through its wrapper.
  //
  const email = ".control-group.pref-email-settings > .controls";
  const messages = "#user-email-messages-level";
  const replies = "#user-email-level";
  const previous = `.select-kit:not(${messages}, ${replies})`;
  const outlet = "span:has(> .user-preferences-notifications-outlet)";
  const tracking = ".user-preferences__tracking-categories-tags-wrapper > div";
  const other = ".control-group.other";

  // The sections in each tab. A section is a key (which picks its
  // title and description in the locale) and the control groups in it.
  // Its heading goes before the first group that is on the page, so
  // it does not matter when the site's settings leave a group out. A
  // section without a description is one where its title seems to say
  // enough next to the controls.
  //
  // The tab itself is the first one in this table with any of its
  // groups on the page. Core's tabs don't share groups, so there is
  // no ambiguity, at least for now.
  //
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

  // The user whose preferences these are, which is not necessarily
  // the current user (staff can edit other users' preferences).
  //
  const user = () => api.container.lookup("controller:user")?.model;

  // Rows that hold a button and nothing to explain it. Each gets a
  // title and a description before the controls, computed on every
  // update since they describe the current state. The password
  // reset row says where the email goes. The two-factor row says
  // whether it is on, and the passkeys row says when there are none.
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

  const settings = () => api.container.lookup("service:site-settings");

  // Hints are short texts under a label that say what a control does.
  // Each is tied to its control with aria-describedby, so a screen
  // reader reads it along with the name. An entry names the anchor
  // that the hint follows and the control in the anchor's group, then
  // the hint's key. Last comes a function that returns the text, for
  // the few hints whose text needs more than a lookup in our locale.
  // The rest default to ours(), which does that lookup.
  //
  const ours = (key, values) => (anchor, tab) =>
    i18n(themePrefix(`preferences.${tab}.hints.${key}`), values?.());

  // Some hints already exist in core as an .instructions element, but
  // below the whole row where nothing ties them to the control. For
  // those hints we copy core's text, and preferences.scss hides the
  // original.
  //
  const instructions = (anchor) => {
    const next = anchor.parentElement.nextElementSibling;

    return next?.matches(".instructions") ? next.textContent.trim() : "";
  };

  // The tracking rows get their key from the row's class, and the
  // email replies hint says how long core waits before it sends one,
  // from the site setting.
  //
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

  // The picker for the users who may message the user has no label of
  // any kind, and gets core's text for it as a label.
  //
  const captions = [
    [
      ".user-allow-pm > .tracking-controls",
      () => i18n("user.allowed_pm_users"),
    ],
  ];

  // The website field takes a full address, and the placeholder shows
  // how one starts.
  //
  const placeholders = [["#edit-website", "https://"]];

  // Icon buttons that get a visible label, since the icon alone seems
  // too cryptic in a list of settings.
  //
  const labels = [
    [
      ".pref-user-status .controls .btn",
      () => i18n(themePrefix("edit_status")),
    ],
  ];

  // Create an element that we add, tagged with its tab.
  //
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

  // The account tab opens with a card that shows the user's avatar and
  // names, with buttons to change the picture and to view the profile.
  // Core puts the avatar control further down among the other
  // settings, and we keep that one (hidden by preferences.scss) and
  // click it from the card's button. The avatar's alt text is
  // empty, since the name next to it says who it is.
  //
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

  // Write a property only when its value differs. Setting textContent
  // replaces the text node even when the text is the same, the
  // observer sees that as a change, and update() would then run again
  // and again.
  //
  const set = (e, property, value) => {
    if (e[property] !== value) {
      e[property] = value;
    }
  };

  // While the model loads, the username comes from core's markup.
  //
  const username = (form) =>
    user()?.username ??
    form
      ?.querySelector(".username-preference__current-username")
      ?.textContent.trim() ??
    "";

  // Bring the card up to date with the user. The picture may have
  // changed since the last render, and so may the name. The change
  // button only shows when core offers the avatar control.
  //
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

  // Core shows the username as text with an edit button, and the field
  // only once that button was pressed. We open the editor right away,
  // so the username reads like every other field. Its save and cancel
  // buttons only show once the value changed (see the input handler
  // below). Each edit button is clicked once, since core renders a new
  // one when the editor closes.
  //
  // The field gets core's label as its name, and core's short
  // instructions for the username as its hint.
  //
  const account = (form) => {
    if (!form.querySelector(":scope > .preferences-profile")) {
      form.querySelector(":scope > .preferences-title").after(profile());
    }

    sync(form, form.querySelector(":scope > .preferences-profile"));

    const group = form.querySelector(":scope > .pref-username");
    const edit = group?.querySelector(".username-preference__edit-username");
    const input = group?.querySelector(".username-preference__input");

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

      // Cancel closes the editor and the button with the focus goes
      // away with it. We open the editor again above and put the focus
      // back in the new field, where the user was.
      //
      if (refocus) {
        refocus = false;
        input.focus();
      }
    }
  };

  // Bring the page in line with the tables above.
  //
  const update = () => {
    const form = document.querySelector(".user-preferences .form-vertical");
    const tab =
      form &&
      Object.keys(tabs).find((t) =>
        tabs[t].some(([, groups]) =>
          groups.some((g) => form.querySelector(`:scope > ${g}`))
        )
      );

    // Drop what we added for another tab, and anything left behind
    // when core replaced the form.
    //
    for (const e of document.querySelectorAll("[data-preferences]")) {
      if (!form?.contains(e) || e.dataset.preferences !== tab) {
        e.remove();
      }
    }

    if (!form) {
      return;
    }

    // A tab that we don't know keeps core's layout.
    //
    form.classList.toggle("preferences-panels", Boolean(tab));

    if (!tab) {
      delete form.dataset.preferencesTab;
      return;
    }

    form.dataset.preferencesTab = tab;

    if (!form.querySelector(":scope > .preferences-title")) {
      form.prepend(title(tab));
    }

    // A heading that is no longer right before its section's first
    // group was moved by a rerender, and we put it back.
    //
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

    for (const [selector, label] of labels) {
      for (const b of form.querySelectorAll(selector)) {
        if (!b.querySelector(".d-button-label")) {
          b.append(element(tab, "span", "d-button-label", label()));
          b.classList.remove("no-text");
        }
      }
    }
  };

  // The username's save and cancel buttons show while the value differs
  // from the current username (see preferences.scss).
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

  // Set when the user cancels the username edit, so that account()
  // puts the focus back. The click is caught in the capture phase,
  // before core's handler removes the button.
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

  // Core renders the tabs whenever it likes, so update() runs after
  // every change to the page. A round that adds elements triggers one
  // more round, which then finds everything in place.
  //
  new MutationObserver(update).observe(document.body, {
    childList: true,
    subtree: true,
  });

  update();

  // We hide the calendar subscriptions tab (see preferences.scss), and
  // a link that still leads there goes to the account tab.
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
