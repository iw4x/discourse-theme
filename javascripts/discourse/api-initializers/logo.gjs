// file      : javascripts/discourse/api-initializers/logo.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { apiInitializer } from "discourse/lib/api";
import Iw4xLogo from "../components/iw4x-logo.gjs";

// Site title with the x in the accent color (see iw4x-logo.gjs).
//
export default apiInitializer((api) => {
  api.renderInOutlet("home-logo-contents", Iw4xLogo);
});
