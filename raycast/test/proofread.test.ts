import assert from "node:assert/strict";
import { test } from "node:test";
import { contextAround, parseProofread } from "../src/lib/proofread.ts";

test("parses a Japanese proofread wrapped in a code fence", () => {
  const raw =
    '```json\n{"language":"ja","corrected":"資料を送ります。","fixes":[{"original":"資料お","revised":"資料を","category":"particle","explanation":"目的語には「を」を使う"}]}\n```';
  assert.deepEqual(parseProofread(raw), {
    language: "ja",
    corrected: "資料を送ります。",
    fixes: [{ original: "資料お", revised: "資料を", category: "particle", explanation: "目的語には「を」を使う" }],
  });
});

test("unknown language and category fall back, broken fixes are dropped", () => {
  const raw = '{"language":"fr","corrected":"x","fixes":[{"original":"a","revised":"b","category":"vibes"},{"revised":"only"}]}';
  const result = parseProofread(raw);
  assert.equal(result.language, "other");
  assert.deepEqual(result.fixes, [{ original: "a", revised: "b", category: "other", explanation: "" }]);
});

test("rejects a response without corrected text", () => {
  assert.throws(() => parseProofread("Sure, here you go."), /JSON を返しませんでした/u);
  assert.throws(() => parseProofread('{"fixes":[]}'), /添削後の文がありません/u);
});

test("shows the text around a fix", () => {
  const text = "Thanks for the review. I has updated the PR and pushed it.";
  assert.equal(contextAround(text, "has", 10), "…review. I has updated t…");
  assert.equal(contextAround(text, "missing"), undefined);
  assert.equal(contextAround(text, ""), undefined);
});
