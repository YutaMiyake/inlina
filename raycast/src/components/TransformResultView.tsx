import { Action, ActionPanel, Detail, Icon, showToast, Toast } from "@raycast/api";
import { useEffect, useState } from "react";
import { diff, toMarkdown } from "../lib/diff.ts";
import { recordReplaced, recordTransform } from "../lib/history.ts";
import { chat } from "../lib/llm.ts";
import { preferences } from "../lib/preferences.ts";
import { isEdit, systemPromptFor, type Prompt } from "../lib/transform.ts";

type State = { phase: "running" } | { phase: "done"; output: string; ms: number; historyId?: string } | { phase: "failed"; message: string };

export function TransformResultView({ text, prompt }: { text: string; prompt: Prompt }) {
  const [state, setState] = useState<State>({ phase: "running" });
  const [attempt, setAttempt] = useState(0);
  const [showsChanges, setShowsChanges] = useState(true);

  useEffect(() => {
    const controller = new AbortController();
    setState({ phase: "running" });
    const started = performance.now();
    const prefs = preferences();
    chat(prefs, systemPromptFor(prompt.prompt), text, controller.signal)
      .then(async (raw) => {
        const output = raw.trim();
        const ms = performance.now() - started;
        setState({ phase: "done", output, ms });
        if (!prefs.saveHistory) return;
        const historyId = await recordTransform({ promptName: prompt.name, model: prefs.model, original: text, output });
        setState({ phase: "done", output, ms, historyId });
      })
      .catch(async (error) => {
        if (controller.signal.aborted) return;
        const message = error instanceof Error ? error.message : String(error);
        setState({ phase: "failed", message });
        await showToast({ style: Toast.Style.Failure, title: `${prompt.name} failed`, message });
      });
    return () => controller.abort();
  }, [text, prompt.prompt, attempt]);

  if (state.phase === "running") {
    return <Detail isLoading navigationTitle={prompt.name} markdown={`Running **${prompt.name}**…\n\n${quote(text)}`} />;
  }

  if (state.phase === "failed") {
    return (
      <Detail
        navigationTitle={prompt.name}
        markdown={`## ${prompt.name} failed\n\n${state.message}`}
        actions={
          <ActionPanel>
            <Action title="Try Again" icon={Icon.ArrowClockwise} onAction={() => setAttempt((n) => n + 1)} />
          </ActionPanel>
        }
      />
    );
  }

  const segments = diff(text, state.output);
  const canShowChanges = isEdit(segments);
  const markdown =
    canShowChanges && showsChanges
      ? `## Changes\n\n${toMarkdown(segments)}\n\n## Result\n\n${quote(state.output)}`
      : `## Result\n\n${state.output}`;

  return (
    <Detail
      navigationTitle={prompt.name}
      markdown={markdown}
      metadata={
        <Detail.Metadata>
          <Detail.Metadata.Label title="Prompt" text={prompt.name} />
          <Detail.Metadata.Label title="Characters" text={`${text.length} → ${state.output.length}`} />
          <Detail.Metadata.Label title="Model" text={`${preferences().model} · ${(state.ms / 1000).toFixed(1)}s`} />
          <Detail.Metadata.Separator />
          <Detail.Metadata.Label title="Original" text={text} />
        </Detail.Metadata>
      }
      actions={
        <ActionPanel>
          <Action.Paste
            title="Replace Selection"
            content={state.output}
            onPaste={() => state.historyId && recordReplaced(state.historyId)}
          />
          <Action.CopyToClipboard title="Copy Result" content={state.output} />
          {canShowChanges && (
            <Action
              title={showsChanges ? "Show Result Only" : "Show Changes"}
              icon={Icon.Eye}
              shortcut={{ modifiers: ["cmd"], key: "d" }}
              onAction={() => setShowsChanges((value) => !value)}
            />
          )}
          <Action
            title="Run Again"
            icon={Icon.ArrowClockwise}
            shortcut={{ modifiers: ["cmd"], key: "r" }}
            onAction={() => setAttempt((n) => n + 1)}
          />
        </ActionPanel>
      }
    />
  );
}

function quote(text: string): string {
  return text
    .split("\n")
    .map((line) => `> ${line}`)
    .join("\n");
}
