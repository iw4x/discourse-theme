import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";

// Sign-in and sign-up pages.
//
// Core draws a separator between the form and the provider buttons
// only on the sign-up page on phones, and in a spot that our layout
// does not use. So we render one on both pages after the form's
// buttons and let auth.scss place it.
//
const AuthSeparator = <template>
  <div class="auth-separator">
    <span>{{i18n "login.or"}}</span>
  </div>
</template>;

export default apiInitializer((api) => {
  api.renderInOutlet("login-after-modal-footer", AuthSeparator);
  api.renderInOutlet("create-account-after-modal-footer", AuthSeparator);

  // Core numbers the sign-in form's controls with a tabindex above zero
  // to set their order. Such numbers move the controls ahead of
  // everything else on the page, and here they also send the focus
  // past the link that emails a sign-in link, which the user reaches
  // only after the button (WCAG 2.4.3). The form's markup follows the
  // order in which the form reads, so we drop the numbers and let the
  // focus follow the markup.
  //
  const order = (root) => {
    const controls = root.querySelectorAll(
      ":is(#login-form, .login-page-cta) [tabindex]"
    );

    for (const e of controls) {
      if (e.tabIndex > 0) {
        e.removeAttribute("tabindex");
      }
    }
  };

  new MutationObserver(() => order(document.body)).observe(document.body, {
    childList: true,
    subtree: true,
  });

  order(document.body);
});
