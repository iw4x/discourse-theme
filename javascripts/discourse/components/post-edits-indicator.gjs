import PostMetaDataEditsIndicator, {
  historyHeat,
} from "discourse/components/post/meta-data/edits-indicator";
import DButton from "discourse/ui-kit/d-button";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";

// Post edit history button.
//
// Core shows the number of edits on the button and names it "post edit
// history", so the name does not contain the visible text (WCAG 2.5.3,
// see post-date.gjs). We start the name with the count. A wiki post
// without edits shows no count, and its name stays as core has it. The
// rest is core's component as is.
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
