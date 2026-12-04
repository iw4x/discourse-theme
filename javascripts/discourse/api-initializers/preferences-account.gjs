import { apiInitializer } from "discourse/lib/api";
import getURL from "discourse/lib/get-url";
import { i18n } from "discourse-i18n";

// Account preferences.
//
// Core lists the account settings as one run of groups. Each group is
// named by a label, but nothing says which groups belong together. We
// split the run into sections and open each with a heading and a line
// that says what the section holds (WCAG 2.4.10). The page then reads
// as a few short lists and a reader who uses headings to move around
// can jump between them. The tab's name goes above the sections as the
// page's heading, since core gives the page none. The styles that draw
// each section as a panel are in preferences.scss.
//
// We insert each heading before its section's first group and leave
// core's elements where they are, so the page is still read in the
// markup's order. Since some groups only show when the site enables
// them (the linked accounts, for example), a section starts at its
// first group that is present.
//
// The profile picture opens the page, in a card that also shows the
// user's name and links to the profile. Core renders the picture's
// group after the username, inside a block that it may render again,
// so moving that group to the top could confuse it. We build the card
// from our elements instead and hide core's group. The card's button
// presses core's button, so the picture is still changed through
// core's dialog.
//
// Core also shows only an icon on the buttons that change the username
// and edit the status. We give each of them a label (WCAG 2.4.4 and
// 2.5.3).
//
export default apiInitializer((api) => {
  const sections = [
    ["identity", ["pref-username"]],
    ["sign_in", ["pref-email"]],
    ["linked_accounts", ["pref-associated-accounts"]],
    [
      "shown_with_name",
      ["pref-title", "pref-user-status", "pref-primary-group"],
    ],
  ];

  const labels = [
    [
      ".pref-username .controls .btn",
      () => i18n(themePrefix("change_username")),
    ],
    [
      ".pref-user-status .controls .btn",
      () => i18n(themePrefix("edit_status")),
    ],
  ];

  const element = (tag, className, text) => {
    const e = document.createElement(tag);

    e.className = className;
    e.dataset.preferencesAccount = "";

    if (text) {
      e.textContent = text;
    }

    return e;
  };

  const heading = (key) => {
    const section = element("div", "preferences-section");

    section.dataset.section = key;
    section.append(
      element("h2", "", i18n(themePrefix(`preferences_account.${key}.title`))),
      element(
        "p",
        "",
        i18n(themePrefix(`preferences_account.${key}.description`))
      )
    );
    return section;
  };

  const title = () => {
    const header = element("div", "preferences-title");

    header.append(
      element("h1", "", i18n("user.preferences_nav.account")),
      element("p", "", i18n(themePrefix("preferences_account.description")))
    );
    return header;
  };

  const profile = () => {
    const card = element("div", "preferences-profile");
    const avatar = element("img", "avatar");
    const names = element("div", "preferences-profile__names");
    const actions = element("div", "preferences-profile__actions");
    const change = element(
      "button",
      "btn btn-default preferences-profile__change",
      i18n(themePrefix("change_picture"))
    );
    const view = element(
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
      element("p", "preferences-profile__name"),
      element("p", "preferences-profile__meta")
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

  const sync = (form, card) => {
    const user = api.container.lookup("controller:user")?.model;
    const image = form.querySelector(".pref-avatar img.avatar");
    const username =
      user?.username ??
      form.querySelector(".username-preference__current-username")
        ?.textContent.trim() ??
      "";

    if (image) {
      set(card.querySelector(".avatar"), "src", image.src);
    }

    set(
      card.querySelector(".preferences-profile__name"),
      "textContent",
      user?.name || username
    );
    set(
      card.querySelector(".preferences-profile__meta"),
      "textContent",
      [`@${username}`, user?.title].filter(Boolean).join(" · ")
    );
    set(
      card.querySelector(".preferences-profile__view"),
      "href",
      new URL(
        getURL(`/u/${encodeURIComponent(username.toLowerCase())}/summary`),
        location.origin
      ).href
    );
    card.querySelector(".preferences-profile__change").hidden =
      !form.querySelector("#edit-avatar");
  };

  const update = () => {
    const form = document.querySelector(
      ".user-preferences .form-vertical:has(> .pref-username)"
    );

    // Core clears a tab's groups when the user moves to another tab,
    // but whatever we put before the first group lies outside what it
    // clears. We remove our elements ourselves once the account groups
    // are gone.
    //
    for (const e of document.querySelectorAll("[data-preferences-account]")) {
      if (!form?.contains(e)) {
        e.remove();
      }
    }

    if (!form) {
      return;
    }

    if (!form.querySelector(":scope > .preferences-title")) {
      form.prepend(title(), profile());
    }

    sync(form, form.querySelector(":scope > .preferences-profile"));

    for (const [key, groups] of sections) {
      const first = groups
        .map((g) => form.querySelector(`:scope > .${g}`))
        .find(Boolean);

      if (
        first &&
        !first.previousElementSibling?.matches(`[data-section="${key}"]`)
      ) {
        form.querySelector(`[data-section="${key}"]`)?.remove();
        first.before(heading(key));
      }
    }

    // Core renders these buttons with the icon alone and marks them as
    // such (no-text). We drop the mark so that they take the padding of
    // a button with text.
    //
    for (const [selector, label] of labels) {
      for (const b of form.querySelectorAll(selector)) {
        if (!b.querySelector(".d-button-label")) {
          b.append(element("span", "d-button-label", label()));
          b.classList.remove("no-text");
        }
      }
    }
  };

  new MutationObserver(update).observe(document.body, {
    childList: true,
    subtree: true,
  });

  update();
});
