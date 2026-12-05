// file      : javascripts/discourse/components/iw4x-logo.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import Component from "@glimmer/component";

// Site title in the header, with the x in the accent color.
//
// The website writes IW4x with a lime x on its dark hero, and we would
// like the header to match. Core writes the title as one text node,
// which no selector can split, so we take over the outlet around the
// logo and write the title ourselves, with the x in a separate span
// (see header.scss). The markup is otherwise core's, so its styles
// still apply.
//
// Note that we only do this where core would show the text title. With
// a logo image, in the minimized header, and for a title that doesn't
// end in an x, we yield to core's contents.
//
export default class Iw4xLogo extends Component {
  get head() {
    const { title, logoUrl, minimized, showMobileLogo } = this.args.outletArgs;

    if (logoUrl || minimized || showMobileLogo || !title?.endsWith("x")) {
      return null;
    }

    return title.slice(0, -1);
  }

  <template>
    {{#if this.head}}
      <div class="text-logo" id="site-text-logo">
        {{this.head}}<span class="iw4x-logo__x">x</span>
      </div>
    {{else}}
      {{yield}}
    {{/if}}
  </template>
}
