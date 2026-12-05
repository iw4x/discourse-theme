// file      : javascripts/discourse/api-initializers/hero.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";
import Iw4xHero from "../components/iw4x-hero.gjs";

// Map scene behind the welcome banner (see lib/hero-scene.js).
//
export default apiInitializer((api) => {
  api.renderInOutlet("welcome-banner-below-input", Iw4xHero);
});
