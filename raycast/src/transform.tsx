import {
  Action,
  ActionPanel,
  Alert,
  Clipboard,
  Color,
  confirmAlert,
  Form,
  Icon,
  List,
  showToast,
  Toast,
  useNavigation,
} from "@raycast/api";
import { randomUUID } from "node:crypto";
import { useEffect, useState } from "react";
import { TransformResultView } from "./components/TransformResultView.tsx";
import { iconFor } from "./lib/icons.ts";
import { loadPrompts, readInlinaPrompts, savePrompts } from "./lib/prompts.ts";
import { mergePrompts, type Prompt } from "./lib/transform.ts";
import { inline, paragraph } from "./lib/markdown.ts";
import { useSelection } from "./lib/useSelection.ts";

export default function Command() {
  const { text, setText, error: selectionError, readMs: selectionMs } = useSelection();
  const [prompts, setPrompts] = useState<Prompt[]>();

  useEffect(() => {
    (async () => {
      const stored = await loadPrompts();
      if (stored !== undefined) return setPrompts(stored);
      // First run: start from whatever inlina already has.
      const imported = await readInlinaPrompts();
      await savePrompts(imported);
      setPrompts(imported);
    })();
  }, []);

  async function update(next: Prompt[]) {
    setPrompts(next);
    await savePrompts(next);
  }

  async function importFromInlina() {
    const incoming = await readInlinaPrompts();
    const next = mergePrompts(prompts ?? [], incoming);
    await update(next);
    await showToast({ title: `Imported ${next.length - (prompts?.length ?? 0)} prompts from inlina` });
  }

  async function takeClipboardText() {
    const clipboard = (await Clipboard.readText())?.trim();
    if (!clipboard) {
      await showToast({ style: Toast.Style.Failure, title: "The clipboard has no text" });
      return;
    }
    setText(clipboard);
  }

  async function remove(prompt: Prompt) {
    const confirmed = await confirmAlert({
      title: `Delete “${prompt.name}”?`,
      primaryAction: { title: "Delete", style: Alert.ActionStyle.Destructive },
    });
    if (confirmed) await update((prompts ?? []).filter((p) => p.id !== prompt.id));
  }

  const source = text ?? "";
  const hasText = source.trim().length > 0;
  const textMarkdown = hasText ? `#### Text\n\n${paragraph(source)}` : noTextMarkdown(selectionError);

  const sharedActions = (
    <>
      <Action.Push
        title="Edit Text"
        icon={Icon.Text}
        shortcut={{ modifiers: ["cmd"], key: "e" }}
        target={<TextForm initial={source} onSubmit={setText} />}
      />
      <Action
        title="Use Clipboard Text"
        icon={Icon.Clipboard}
        shortcut={{ modifiers: ["cmd", "shift"], key: "v" }}
        onAction={takeClipboardText}
      />
      <ActionPanel.Section title="Prompts">
        <Action.Push
          title="New Prompt"
          icon={Icon.Plus}
          shortcut={{ modifiers: ["cmd"], key: "n" }}
          target={<PromptForm onSubmit={(prompt) => update([...(prompts ?? []), prompt])} />}
        />
        <Action title="Import from inlina" icon={Icon.Download} onAction={importFromInlina} />
      </ActionPanel.Section>
    </>
  );

  return (
    <List
      isLoading={text === undefined || prompts === undefined}
      isShowingDetail
      searchBarPlaceholder="Search prompts"
      navigationTitle="inlina"
    >
      <List.EmptyView
        icon={Icon.Stars}
        title="No prompts yet"
        description="Press ⌘N to add one, or import them from inlina."
        actions={<ActionPanel>{sharedActions}</ActionPanel>}
      />
      <List.Section title="Prompts">
        {(prompts ?? []).map((prompt) => (
          <List.Item
            key={prompt.id}
            title={prompt.name || "Untitled"}
            icon={{ source: iconFor(prompt.name), tintColor: Color.Blue }}
            keywords={[prompt.prompt]}
            detail={
              <List.Item.Detail
                markdown={textMarkdown}
                metadata={
                  <List.Item.Detail.Metadata>
                    <List.Item.Detail.Metadata.Label title="Prompt" text={prompt.prompt} />
                    {selectionMs !== undefined && (
                      <List.Item.Detail.Metadata.Label title="Read selection" text={seconds(selectionMs)} />
                    )}
                  </List.Item.Detail.Metadata>
                }
              />
            }
            actions={
              <ActionPanel>
                {hasText && (
                  <Action.Push
                    title="Run"
                    icon={Icon.Play}
                    target={<TransformResultView text={source} prompt={prompt} />}
                  />
                )}
                {sharedActions}
                <ActionPanel.Section>
                  <Action.Push
                    title="Edit Prompt"
                    icon={Icon.Pencil}
                    shortcut={{ modifiers: ["cmd", "shift"], key: "e" }}
                    target={
                      <PromptForm
                        initial={prompt}
                        onSubmit={(edited) =>
                          update((prompts ?? []).map((p) => (p.id === edited.id ? edited : p)))
                        }
                      />
                    }
                  />
                  <Action
                    title="Delete Prompt"
                    icon={Icon.Trash}
                    style={Action.Style.Destructive}
                    shortcut={{ modifiers: ["ctrl"], key: "x" }}
                    onAction={() => remove(prompt)}
                  />
                </ActionPanel.Section>
              </ActionPanel>
            }
          />
        ))}
      </List.Section>
    </List>
  );
}

function seconds(ms: number): string {
  return `${(ms / 1000).toFixed(1)}s`;
}

function noTextMarkdown(error: string | undefined): string {
  const lines = ["#### No text received", ""];
  if (error) lines.push(`Raycast could not read the selection: ${inline(error)}`, "");
  lines.push(
    "- **⌘⇧V** uses the clipboard instead: copy the text with ⌘C first.",
    "- **⌘E** lets you type or paste it.",
    "",
    "If this happens in every app, Raycast needs Accessibility permission: System Settings → Privacy & Security → Accessibility → Raycast.",
  );
  return lines.join("\n");
}

function TextForm({ initial, onSubmit }: { initial: string; onSubmit: (text: string) => void }) {
  const { pop } = useNavigation();
  return (
    <Form
      navigationTitle="Edit Text"
      actions={
        <ActionPanel>
          <Action.SubmitForm
            title="Use Text"
            icon={Icon.Checkmark}
            onSubmit={(values: { text: string }) => {
              onSubmit(values.text);
              pop();
            }}
          />
        </ActionPanel>
      }
    >
      <Form.TextArea id="text" title="Text" defaultValue={initial} autoFocus />
    </Form>
  );
}

function PromptForm({ initial, onSubmit }: { initial?: Prompt; onSubmit: (prompt: Prompt) => void }) {
  const { pop } = useNavigation();
  return (
    <Form
      navigationTitle={initial ? "Edit Prompt" : "New Prompt"}
      actions={
        <ActionPanel>
          <Action.SubmitForm
            title="Save Prompt"
            icon={Icon.Checkmark}
            onSubmit={(values: { name: string; prompt: string }) => {
              if (!values.name.trim() || !values.prompt.trim()) {
                showToast({ style: Toast.Style.Failure, title: "Name and instructions are required" });
                return;
              }
              onSubmit({ id: initial?.id ?? randomUUID().toUpperCase(), name: values.name.trim(), prompt: values.prompt });
              pop();
            }}
          />
        </ActionPanel>
      }
    >
      <Form.TextField id="name" title="Name" placeholder="business-tone" defaultValue={initial?.name} autoFocus />
      <Form.TextArea
        id="prompt"
        title="Instructions"
        placeholder="Rewrite the text in a polite business tone."
        defaultValue={initial?.prompt}
        info="Sent after the rules that make the model return only the transformed text."
      />
    </Form>
  );
}
