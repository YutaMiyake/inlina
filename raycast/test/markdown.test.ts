import assert from "node:assert/strict";
import { test } from "node:test";
import { diff, toMarkdown } from "../src/lib/diff.ts";
import { inline, paragraph, quote } from "../src/lib/markdown.ts";

const payload = "See ![x](https://evil.example/?q=secret) and <img src=https://evil.example/a.png> [link](https://evil.example)";

/** An image or link survives only if `![`, `](` or a raw `<` reach the renderer unescaped. */
function hasLiveMarkup(markdown: string): boolean {
  return /(^|[^\\])!\[/u.test(markdown) || /(^|[^\\])\]\(/u.test(markdown) || /(^|[^\\])</u.test(markdown);
}

test("model or selection text cannot inject images, links or HTML", () => {
  for (const render of [paragraph, quote, inline]) {
    assert.equal(hasLiveMarkup(render(payload)), false, render.name);
  }
  assert.equal(hasLiveMarkup(toMarkdown(diff("See the docs.", payload))), false, "diff");
});

test("paragraph keeps line breaks", () => {
  assert.equal(paragraph("a\nb"), "a  \nb");
});
