// file      : javascripts/discourse/api-initializers/auth.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";

// Separator between the login and signup forms and the provider
// buttons, which auth.scss places.
//
const AuthSeparator = <template>
  <div class="auth-separator">
    <span>{{i18n "login.or"}}</span>
  </div>
</template>;

export default apiInitializer((api) => {
  api.renderInOutlet("login-after-modal-footer", AuthSeparator);
  api.renderInOutlet("create-account-after-modal-footer", AuthSeparator);

  // Core gives the login form's controls a positive tabindex (1 to 3),
  // which puts them ahead of everything else on the page in the Tab
  // order and, among themselves, in the order of those numbers. That
  // order seems to follow an older form layout. In ours Tab then jumps
  // between the fields and the links in an order that the page does
  // not show, which is what WCAG asks to avoid (2.4.3). Our layout
  // already puts the form first, so we drop the positive values and
  // let the order follow the page.
  //
  // The form comes and goes with the route, and so we watch the page
  // for it. The query only looks inside the form, which seems cheap
  // enough to run on every change, though perhaps observing a
  // narrower target than the whole body would do as well.
  //
  // For details see:
  //
  // https://www.w3.org/WAI/WCAG22/Understanding/focus-order.html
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
