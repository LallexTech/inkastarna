import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

const source = readFileSync("public/fight-club/anthem.js", "utf8");

class Element {
  children: Element[] = [];
  listeners = new Map<string, (event: { target: Element }) => void>();
  attributes = new Map<string, string>();
  append(...children: Element[]) { this.children.push(...children); }
  appendChild(child: Element) { this.children.push(child); }
  contains(child: Element): boolean { return this === child || this.children.includes(child); }
  setAttribute(name: string, value: string) { this.attributes.set(name, value); }
  addEventListener(name: string, fn: (event: { target: Element }) => void) { this.listeners.set(name, fn); }
  click() { this.listeners.get("click")?.({ target: this }); }
}

function setup(initial = "on") {
  const instances: MockAudio[] = [];
  class MockAudio {
    paused = true;
    onended: (() => void) | null = null;
    onerror: (() => void) | null = null;
    constructor(public src: string) { instances.push(this); }
    play() { this.paused = false; return Promise.resolve(); }
    pause() { this.paused = true; }
    removeAttribute() {}
    load() {}
  }
  const body = new Element();
  const events = new Map<string, (event: { target: Element }) => void>();
  const storage = new Map([["fight-club-music", initial]]);
  runInNewContext(source, {
    Audio: MockAudio,
    document: { body, createElement: () => new Element(), addEventListener: (name: string, fn: (event: { target: Element }) => void) => events.set(name, fn) },
    window: { addEventListener() {} },
    localStorage: { getItem: (key: string) => storage.get(key), setItem: (key: string, value: string) => storage.set(key, value) },
  });
  const [toggle, next] = body.children[0].children;
  return { instances, toggle, next, events, storage };
}

test("music starts on interaction and advances through all tracks in order", () => {
  const { instances, next, events } = setup();
  assert.equal(instances[0].paused, true);
  events.get("pointerdown")?.({ target: new Element() });
  assert.equal(instances[0].paused, false);
  for (let i = 0; i < 5; i++) instances[i].onended?.();
  assert.deepEqual(instances.map(a => a.src), [
    "/api/fight-club/anthem", "/api/fight-club/anthem?track=keepers",
    "/api/fight-club/anthem?track=speed", "/api/fight-club/anthem?track=style",
    "/api/fight-club/anthem?track=team", "/api/fight-club/anthem",
  ]);
  next.click();
  assert.equal(instances.at(-1)?.src, "/api/fight-club/anthem?track=keepers");
});

test("mute preference persists and failed tracks stop retrying", () => {
  const { instances, toggle, storage } = setup("off");
  toggle.click();
  assert.equal(storage.get("fight-club-music"), "on");
  toggle.click();
  assert.equal(storage.get("fight-club-music"), "off");
  toggle.click();
  for (let i = 0; i < 5; i++) instances[i].onerror?.();
  assert.equal(instances.length, 5);
  assert.equal(toggle.attributes.get("aria-pressed"), "false");
});
