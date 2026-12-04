// file      : javascripts/discourse/components/post-edits-indicator.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import PostMetaDataEditsIndicator, {
  historyHeat,
} from "discourse/components/post/meta-data/edits-indicator";
import DButton from "discourse/ui-kit/d-button";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";

// Post edits indicator.
//
// Core shows the number of edits on the button ("2") and names it
// "Post edit history", so the name leaves the number out. As with
// the post date (see post-date.gjs), we put the visible text first
// ("2 edits, post edit history"). A post without edits has no
// number on its button, and there core's name already fits.
//
export default class PostEditsIndicator extends PostMetaDataEditsIndicator {
  get ariaLabel() {
    const count = this.label;

    return count
      ? i18n(themePrefix("post_edits"), { count })
      : i18n("post.edit_history");
  }

  <template>
    <div class="post-info edits">
      <DButton
        class={{dConcatClass
          "btn-flat"
          (historyHeat this.siteSettings this.updatedAt)
          (if @post.wiki "wiki")
        }}
        @action={{this.onPostEditsIndicatorClick}}
        @icon={{this.icon}}
        @translatedAriaLabel={{this.ariaLabel}}
        @translatedLabel={{this.label}}
        @translatedTitle={{this.title}}
      />
    </div>
  </template>
}
