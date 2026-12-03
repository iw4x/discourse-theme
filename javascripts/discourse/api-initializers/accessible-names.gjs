import { apiInitializer } from "discourse/lib/api";
import PostDate from "../components/post-date";
import PostEditsIndicator from "../components/post-edits-indicator";

// Accessible names.
//
// Core names a few controls with text that differs from what they
// show, which leaves people who use speech input nothing to say for
// them (WCAG 2.5.3). We fix those here.
//
export default apiInitializer((api) => {
  // The post date and the edit history button sit in the post header,
  // which core builds from a list of components that themes may change.
  // We replace the two with variants that only change the name (see
  // post-date.gjs and post-edits-indicator.gjs).
  //
  api.registerValueTransformer("post-meta-data-infos", ({ value: dag }) => {
    dag.replace("date", PostDate);
    dag.replace("edits_indicator", PostEditsIndicator);
  });
});
