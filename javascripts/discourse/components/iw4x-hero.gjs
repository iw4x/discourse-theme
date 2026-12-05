// file      : javascripts/discourse/components/iw4x-hero.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import Component from "@glimmer/component";
import { modifier } from "ember-modifier";
import { attach, supported } from "../lib/hero-scene.js";

// Host for the map scene (see lib/hero-scene.js).
//
// We render into the outlet below the search field, which places us
// inside the banner's wrap. Core positions the wrap, which makes it our
// containing block, and the scene stretches us out from there (see
// resize() in hero-scene.js). The modifier hands our element to the
// scene, and the function that it returns is the modifier's teardown,
// which takes the scene away again when Ember removes us.
//
// Without WebGL 2, and with the scene turned off, we render nothing at
// all, and the banner stays as core draws it.
//
export default class Iw4xHero extends Component {
  scene = modifier((element) => attach(element, settings.hero_origin));

  get supported() {
    return settings.hero_enabled && supported(settings.hero_origin);
  }

  <template>
    {{#if this.supported}}
      <div aria-hidden="true" class="iw4x-hero" {{this.scene}}></div>
    {{/if}}
  </template>
}
