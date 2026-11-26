import { Action, ActionPanel, Color, Icon, List, showToast, Toast } from "@raycast/api";
import { useEffect, useState } from "react";
import { diff, toMarkdown } from "../lib/diff.ts";
import { recordReplaced, recordTransform } from "../lib/history.ts";
import { chat } from "../lib/llm.ts";
import { preferences } from "../lib/preferences.ts";
import {
  CATEGORY_LABELS,
  contextAround,
  parseProofread,
  PROOFREAD_SYSTEM_PROMPT,
  type Category,
  type Fix,
  type Proofread,
} from "../lib/proofread.ts";

type State =
  | { phase: "running" }
  | { phase: "done"; result: Proofread; ms: number; historyId?: string }
  | { phase: "failed"; message: string };

const CATEGORY_COLORS: Partial<Record<Category, Color>> = {
  grammar: Color.Red,
  tense: Color.Red,
  particle: Color.Red,
  spelling: Color.Orange,
  article: Color.Orange,
  preposition: Color.Orange,
  politeness: Color.Purple,
  "word-choice": Color.Blue,
  naturalness: Color.Blue,
  consistency: Color.Yellow,
  punctuation: Color.Yellow,
};

const LANGUAGE_LABELS = { en: "英語", ja: "日本語", other: "その他" } as const;

export function ProofreadView({ text }: { text: string }) {
  const [state, setState] = useState<State>({ phase: "running" });
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    const controller = new AbortController();
    setState({ phase: "running" });
    const started = performance.now();
    const prefs = preferences();
    chat(prefs, PROOFREAD_SYSTEM_PROMPT, text, controller.signal)
      .then(async (raw) => {
        const result = parseProofread(raw);
        const ms = performance.now() - started;
        setState({ phase: "done", result, ms });
        if (!prefs.saveHistory || result.corrected === text) return;
        const historyId = await recordTransform({
          promptName: "添削",
          model: prefs.model,
          original: text,
          output: result.corrected,
          fixes: result.fixes,
        });
        setState({ phase: "done", result, ms, historyId });
      })
      .catch(async (error) => {
        if (controller.signal.aborted) return;
        const message = error instanceof Error ? error.message : String(error);
        setState({ phase: "failed", message });
        await showToast({ style: Toast.Style.Failure, title: "添削に失敗しました", message });
      });
    return () => controller.abort();
  }, [text, attempt]);

  const retry = <Action title="もう一度" icon={Icon.ArrowClockwise} shortcut={{ modifiers: ["cmd"], key: "r" }} onAction={() => setAttempt((n) => n + 1)} />;

  if (state.phase !== "done") {
    return (
      <List isLoading={state.phase === "running"} isShowingDetail navigationTitle="添削">
        <List.Item
          title={state.phase === "running" ? "添削しています…" : "添削に失敗しました"}
          icon={state.phase === "running" ? Icon.Hourglass : { source: Icon.XMarkCircle, tintColor: Color.Red }}
          detail={
            <List.Item.Detail
              markdown={state.phase === "running" ? quote(text) : `${state.message}\n\n拡張の設定で Base URL・API key・Model を確認してください。`}
            />
          }
          actions={state.phase === "failed" ? <ActionPanel>{retry}</ActionPanel> : undefined}
        />
      </List>
    );
  }

  const { result, ms, historyId } = state;
  const unchanged = result.corrected === text;
  const actions = (
    <ActionPanel>
      {!unchanged && (
        <Action.Paste
          title="添削後の文で置き換える"
          content={result.corrected}
          onPaste={() => historyId && recordReplaced(historyId)}
        />
      )}
      <Action.CopyToClipboard title="添削後の文をコピー" content={result.corrected} />
      {retry}
    </ActionPanel>
  );

  return (
    <List isShowingDetail navigationTitle="添削" searchBarPlaceholder="修正を絞り込む">
      <List.Section title={`${LANGUAGE_LABELS[result.language]} · ${result.fixes.length} 件 · ${(ms / 1000).toFixed(1)}s`}>
        <List.Item
          title={unchanged ? "直すところはありません" : "全体"}
          icon={unchanged ? { source: Icon.CheckCircle, tintColor: Color.Green } : Icon.Document}
          detail={<List.Item.Detail markdown={overviewMarkdown(text, result)} />}
          actions={actions}
        />
      </List.Section>
      {result.fixes.length > 0 && (
        <List.Section title="修正">
          {result.fixes.map((fix, index) => (
            <List.Item
              key={index}
              title={`${fix.original || "(なし)"} → ${fix.revised || "(削除)"}`}
              keywords={[fix.explanation, CATEGORY_LABELS[fix.category]]}
              icon={{ source: Icon.Dot, tintColor: CATEGORY_COLORS[fix.category] ?? Color.SecondaryText }}
              accessories={[{ tag: { value: CATEGORY_LABELS[fix.category], color: CATEGORY_COLORS[fix.category] } }]}
              detail={<List.Item.Detail markdown={fixMarkdown(text, result.corrected, fix)} />}
              actions={actions}
            />
          ))}
        </List.Section>
      )}
    </List>
  );
}

function overviewMarkdown(text: string, result: Proofread): string {
  if (result.corrected === text) return `## そのままで大丈夫です\n\n${quote(text)}`;
  return `## 変更箇所\n\n${toMarkdown(diff(text, result.corrected))}\n\n## 添削後\n\n${quote(result.corrected)}`;
}

function fixMarkdown(text: string, corrected: string, fix: Fix): string {
  const lines = [`## ~~${inline(fix.original)}~~ → **${inline(fix.revised)}**`, "", `_${CATEGORY_LABELS[fix.category]}_`];
  if (fix.explanation) lines.push("", fix.explanation);
  const before = contextAround(text, fix.original);
  const after = contextAround(corrected, fix.revised);
  if (before || after) {
    lines.push("", "---", "");
    if (before) lines.push("**元の文**", "", quote(before), "");
    if (after) lines.push("**添削後**", "", quote(after));
  }
  return lines.join("\n");
}

function quote(text: string): string {
  return text
    .split("\n")
    .map((line) => `> ${line}`)
    .join("\n");
}

function inline(text: string): string {
  return (text || " ").replace(/([\\`*_~[\]])/gu, "\\$1").replace(/\n/gu, " ");
}
