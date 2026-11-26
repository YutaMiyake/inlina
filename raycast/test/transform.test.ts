import assert from "node:assert/strict";
import { test } from "node:test";
import { diff, toMarkdown } from "../src/lib/diff.ts";
import {
  appendRecord,
  BASE_SYSTEM_PROMPT,
  HISTORY_LIMIT,
  isEdit,
  markReplaced,
  mergePrompts,
  parseInlinaPrompts,
  systemPromptFor,
  type HistoryRecord,
} from "../src/lib/transform.ts";

test("reads inlina's prompt JSON and skips malformed entries", () => {
  const json = JSON.stringify([
    { id: "A", name: "business-tone", prompt: "Be polite." },
    { id: "B", name: 3, prompt: "broken" },
  ]);
  assert.deepEqual(parseInlinaPrompts(json), [{ id: "A", name: "business-tone", prompt: "Be polite." }]);
});

test("re-importing keeps existing prompts and adds only new ids", () => {
  const current = [{ id: "A", name: "edited locally", prompt: "x" }];
  const incoming = [
    { id: "A", name: "business-tone", prompt: "Be polite." },
    { id: "B", name: "casual-tone", prompt: "Be casual." },
  ];
  assert.deepEqual(mergePrompts(current, incoming), [current[0], incoming[1]]);
});

test("prompt instructions follow the shared rules", () => {
  const prompt = systemPromptFor("Make it polite.");
  assert.ok(prompt.startsWith(BASE_SYSTEM_PROMPT));
  assert.ok(prompt.endsWith("Make it polite."));
});

test("small fixes count as edits, translations do not", () => {
  assert.equal(isEdit(diff("I has a pen", "I have a pen")), true);
  assert.equal(isEdit(diff("ペンを持っています", "I have a pen")), false);
  assert.equal(isEdit(diff("same", "same")), false);
});

test("marks the replaced word in the diff", () => {
  assert.deepEqual(diff("I has a pen", "I have a pen"), [
    { kind: "unchanged", text: "I " },
    { kind: "removed", text: "has" },
    { kind: "inserted", text: "have" },
    { kind: "unchanged", text: " a pen" },
  ]);
});

test("both sides can be rebuilt from the diff", () => {
  const original = "Please review the the PR when you have time.";
  const revised = "Could you review the PR when you have a moment?";
  const segments = diff(original, revised);
  assert.equal(segments.filter((s) => s.kind !== "inserted").map((s) => s.text).join(""), original);
  assert.equal(segments.filter((s) => s.kind !== "removed").map((s) => s.text).join(""), revised);
});

test("renders the diff as markdown without swallowing spaces", () => {
  assert.equal(toMarkdown(diff("I has a pen", "I have a pen")), "I ~~has~~**have** a pen");
});

test("history keeps newest first, caps its size and marks replacements", () => {
  const record = (id: string): HistoryRecord => ({
    id,
    createdAt: "2026-11-26T00:00:00.000Z",
    promptName: "p",
    model: "m",
    original: "a",
    output: "b",
    replaced: false,
  });
  const full = Array.from({ length: HISTORY_LIMIT }, (_, i) => record(String(i)));
  const next = appendRecord(full, record("new"));
  assert.equal(next.length, HISTORY_LIMIT);
  assert.equal(next[0].id, "new");
  assert.equal(markReplaced(next, "new")[0].replaced, true);
});
