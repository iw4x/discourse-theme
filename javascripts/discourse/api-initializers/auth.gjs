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

});
