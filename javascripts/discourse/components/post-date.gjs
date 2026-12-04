// file      : javascripts/discourse/components/post-date.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { on } from "@ember/modifier";
import PostMetaDataDate from "discourse/components/post/meta-data/date";
import { relativeAge } from "discourse/lib/formatter";
import { and } from "discourse/truth-helpers";
import DRelativeDate from "discourse/ui-kit/d-relative-date";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";

// Post date.
//
// Core shows a post's age in the tiny format ("3d") and gives the
// link a label in the medium one ("3 days ago"). A screen reader then
// announces a name that does not contain the text on screen, and a
// speech user who says "click 3d" finds no such link. WCAG at level
// A asks that the name contains the visible text (2.5.3). So we start
// the label with the tiny age and follow it with core's.
//
// For details see:
//
// https://www.w3.org/WAI/WCAG22/Understanding/label-in-name.html
//
export default class PostDate extends PostMetaDataDate {
  get label() {
    const date = this.args.post.displayDate;

    if (!date) {
      return this.srDate;
    }

    // Core seems to bump this tracked reference whenever it refreshes
    // relative dates. Reading it here makes the label follow along.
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
