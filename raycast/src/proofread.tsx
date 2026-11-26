import { Action, ActionPanel, Clipboard, Detail, Form, Icon, useNavigation } from "@raycast/api";
import { useEffect, useState } from "react";
import { ProofreadView } from "./components/ProofreadView.tsx";
import { useSelection } from "./lib/useSelection.ts";

export default function Command() {
  const { text, error } = useSelection();

  if (text === undefined) return <Detail isLoading markdown="" />;
  if (text.trim()) return <ProofreadView text={text} />;
  return <TextInput error={error} />;
}

function TextInput({ error }: { error?: string }) {
  const { push } = useNavigation();
  const [clipboard, setClipboard] = useState<string>();

  useEffect(() => {
    Clipboard.readText().then((value) => setClipboard(value ?? ""));
  }, []);

  if (clipboard === undefined) return <Detail isLoading markdown="" />;

  return (
    <Form
      navigationTitle="添削"
      actions={
        <ActionPanel>
          <Action.SubmitForm
            title="添削する"
            icon={Icon.Checkmark}
            onSubmit={(values: { text: string }) => {
              if (values.text.trim()) push(<ProofreadView text={values.text} />);
            }}
          />
        </ActionPanel>
      }
    >
      <Form.Description
        text={
          error
            ? `選択中の文を読めませんでした(${error})。クリップボードの中身を入れてあります。`
            : "文が選択されていません。クリップボードの中身を入れてあります。"
        }
      />
      <Form.TextArea id="text" title="文" defaultValue={clipboard} autoFocus />
    </Form>
  );
}
