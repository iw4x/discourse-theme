import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";

// Account preferences.
//
// Core lists the account settings as one run of groups. Each group is
// named by a label, but nothing says which groups belong together. We
// split the run into sections and open each with a heading and a line
// that says what the section holds (WCAG 2.4.10). The page then reads
// as a few short lists and a reader who uses headings to move around
// can jump between them. The styles that draw each section as a panel
// are in preferences.scss.
//
// We insert each heading before its section's first group and leave
// core's elements where they are, so the page is still read in the
// markup's order. Since some groups only show when the site enables
// them (the linked accounts, for example), a section starts at its
// first group that is present.
//
// Core also shows only an icon on the buttons that change the username
// and the picture, and on the one that edits the status. We give each
// of them a label (WCAG 2.4.4 and 2.5.3). The picture's label repeats
// the name that core gives the button, so that the name which a person
// sees is also the name that they can say.
//
export default apiInitializer(() => {
  const sections = [
    ["identity", ["pref-username", "pref-avatar"]],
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
    ["#edit-avatar", () => i18n("user.change_avatar.title")],
    [
      ".pref-user-status .controls .btn",
      () => i18n(themePrefix("edit_status")),
    ],
  ];

  const heading = (key) => {
    const section = document.createElement("div");
    const h = document.createElement("h2");
    const p = document.createElement("p");

    section.className = "preferences-section";
    section.dataset.section = key;
    h.textContent = i18n(themePrefix(`preferences_account.${key}.title`));
    p.textContent = i18n(themePrefix(`preferences_account.${key}.description`));
    section.append(h, p);
    return section;
  };

  const update = () => {
    const form = document.querySelector(
      ".user-preferences .form-vertical:has(> .pref-username)"
    );

    if (!form) {
      return;
    }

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
          const span = document.createElement("span");

          span.className = "d-button-label";
          span.textContent = label();
          b.append(span);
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
