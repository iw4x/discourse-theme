import { on } from "@ember/modifier";
import PostMetaDataDate from "discourse/components/post/meta-data/date";
import { relativeAge } from "discourse/lib/formatter";
import { and } from "discourse/truth-helpers";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";

// Post date link.
//
// Core shows a short date (5h) and names the link with the long form
// of the same date (5 hours ago). A person who uses speech input says
// what they see, and a name that does not contain the visible text
// gives them nothing to say (WCAG 2.5.3). So we start the name with the
// short date and keep the long form after it for screen readers. The
// rest is core's component as is.
//
export default class PostDate extends PostMetaDataDate {
  get label() {
    const date = this.args.post.displayDate;

    if (!date) {
      return this.srDate;
    }

    // Read the reference that core updates on a timer so that the name
    // follows the visible date as it ages.
    //
    this.a11y.autoUpdatingRelativeDateRef;

    const tiny = relativeAge(new Date(date), {
      format: "tiny",
      wrapInSpan: false,
    });

    return this.srDate ? `${tiny}, ${this.srDate}` : tiny;
  }

  <template>
    <div class="post-info post-date">
      <a
        aria-label={{this.label}}
        class={{dConcatClass
          "post-date"
          (if (and @post.wiki @post.last_wiki_edit) "last-wiki-edit")
        }}
        href={{@post.shareUrl}}
        title={{i18n "post.sr_date"}}
        {{on "click" this.showShareModal}}
      >
        <span aria-hidden="true">
          <DRelativeDate @date={{@post.displayDate}} />
        </span>
      </a>
    </div>
  </template>
}
