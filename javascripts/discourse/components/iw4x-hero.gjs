// file      : javascripts/discourse/components/iw4x-hero.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import Component from "@glimmer/component";
import { modifier } from "ember-modifier";
import bodyClass from "discourse/helpers/body-class";
import { attach, supported } from "../lib/hero-scene.js";

// Host for the map scene (see lib/hero-scene.js).
//
// We are rendered into the outlet below the search field, inside the banner
// (see api-initializers/hero.gjs), and the host goes into the body from there.
// The banner sits in the content column, which moves whenever the sidebar
// comes and goes. A host inside it would move along, and the scene would then
// have to measure the move and undo it, a frame late. In the body the page is
// the host's containing block, so the stylesheet alone keeps the host across
// the window (see hero.scss), and the scene only follows the banner's top and
// height (see place() in hero-scene.js). Glimmer still removes the host along
// with us.
//
// The modifier hands the host to the scene and returns the function that
// takes the scene away again, which Ember calls as the modifier's
// teardown.
//
// Without WebGL 2, and with the scene turned off, we render nothing at
// all, the body class included. The class is what gives the banner its
// taller layout (see hero.scss), so the banner then stays as core lays
// it out.
//
export default class Iw4xHero extends Component {
  scene = modifier((element) => attach(element, settings.hero_origin));

  get supported() {
    return settings.hero_enabled && supported(settings.hero_origin);
  }

  get body() {
    return document.body;
  }

  <template>
    {{#if this.supported}}
      {{bodyClass "iw4x-hero--enabled"}}
      {{#in-element this.body insertBefore=null}}
        <div aria-hidden="true" class="iw4x-hero" {{this.scene}}></div>
      {{/in-element}}
    {{/if}}
  </template>
}
