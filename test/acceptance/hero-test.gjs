// file      : test/acceptance/hero-test.gjs
// license   : GNU GPL v3, see accompanying LICENSE.md file

import { visit, waitUntil } from "@ember/test-helpers";
import { test } from "qunit";
import sinon from "sinon";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";
import { loader, reset } from "../../discourse/lib/hero-scene.js";

// The loader is replaced in every test, so that nothing goes to the
// network and nothing needs a GPU, which the test browser may well
// lack. The fake createScene() hands back a scene that records what we
// do with it.
//
const shots = {
  mp_test: {
    target: [0, 0, 0],
    radius: 10,
    height: 5,
    heading: 0,
    arc: [-10, 10],
    period: 20,
    grade: { exposure: 1 },
  },
};

function fakeScene() {
  return {
    renderer: {
      dispose: sinon.spy(),
      forceContextLoss: sinon.spy(),
    },
    camera: {
      fov: 0,
      position: { set: sinon.spy() },
      lookAt: sinon.spy(),
    },
    setSize: sinon.spy(),
    render: sinon.spy(),
  };
}

const ready = () =>
  waitUntil(() => document.querySelector(".iw4x-hero[data-ready]"), {
    timeout: 5000,
  });

acceptance("iw4x | hero", function (needs) {
  needs.settings({ enable_welcome_banner: true });

  needs.hooks.beforeEach(function () {
    this.scene = fakeScene();
    this.createScene = sinon.stub().resolves(this.scene);

    sinon.stub(loader, "webgl2").returns(true);
    sinon.stub(loader, "fetchShots").resolves(shots);
    sinon
      .stub(loader, "importScene")
      .resolves({ createScene: this.createScene });
  });

  needs.hooks.afterEach(function () {
    reset();
    settings.hero_enabled = true;
  });

  test("draws the scene behind the banner", async function (assert) {
    await visit("/");

    assert.dom(".welcome-banner").exists();
    assert.dom("body > .iw4x-hero").exists("hosted in the body");
    assert.dom(".iw4x-hero").hasAttribute("aria-hidden", "true");
    assert.dom(document.body).hasClass("iw4x-hero--enabled");

    await ready();

    assert.dom(".iw4x-hero > canvas").exists();
    assert.true(this.createScene.calledOnce);

    const [, options] = this.createScene.firstCall.args;
    assert.true(options.base.endsWith("/hero/maps/mp_test/"));
    assert.deepEqual(options.params, shots.mp_test.grade);
    assert.true(this.scene.render.called, "draws a first frame");
    assert.true(this.scene.setSize.called, "sizes the drawing buffer");
  });

  test("keeps the plain banner without WebGL 2", async function (assert) {
    loader.webgl2.returns(false);
    await visit("/");

    assert.dom(".welcome-banner").exists();
    assert.dom(".iw4x-hero").doesNotExist();
    assert.dom(document.body).doesNotHaveClass("iw4x-hero--enabled");
    assert.true(loader.importScene.notCalled);
  });

  test("keeps the plain banner when turned off", async function (assert) {
    settings.hero_enabled = false;
    await visit("/");

    assert.dom(".iw4x-hero").doesNotExist();
    assert.true(loader.webgl2.notCalled);
  });

  test("keeps the plain banner when loading fails", async function (assert) {
    loader.importScene.rejects(new Error("offline"));
    const warn = sinon.stub(console, "warn");

    await visit("/");
    await waitUntil(() => warn.called, { timeout: 5000 });

    assert.dom(".iw4x-hero").doesNotHaveAttribute("data-ready");
    assert.dom(".iw4x-hero > canvas").doesNotExist();

    // A banner that comes back after a failure stays plain. We don't
    // try again, and we don't warn again.
    //
    await visit("/about");
    await visit("/");

    assert.true(loader.importScene.calledOnce);
    assert.true(warn.calledOnce);
  });

  test("moves one scene between banners", async function (assert) {
    await visit("/");
    await ready();
    const canvas = document.querySelector(".iw4x-hero > canvas");

    await visit("/about");
    assert.dom(".welcome-banner").doesNotExist();
    assert.false(canvas.isConnected, "leaves the page with the banner");

    await visit("/");
    await ready();

    assert.strictEqual(
      document.querySelector(".iw4x-hero > canvas"),
      canvas,
      "reuses the canvas"
    );
    assert.true(this.createScene.calledOnce);
    assert.true(this.scene.renderer.dispose.notCalled);
  });

  test("frees the GPU memory on reset", async function (assert) {
    await visit("/");
    await ready();

    reset();

    assert.true(this.scene.renderer.dispose.calledOnce);
    assert.true(this.scene.renderer.forceContextLoss.calledOnce);
  });
});
