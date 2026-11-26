import { getSelectedText } from "@raycast/api";
import { useEffect, useRef, useState } from "react";

export interface Selection {
  /** undefined while reading, "" when nothing could be read. */
  text: string | undefined;
  setText: (text: string) => void;
  error: string | undefined;
  readMs: number | undefined;
}

export function useSelection(): Selection {
  const [text, setText] = useState<string>();
  const [error, setError] = useState<string>();
  const [readMs, setReadMs] = useState<number>();
  const captured = useRef(false);

  useEffect(() => {
    // Dev mode mounts twice; the second read runs after Raycast took focus and fails, so it must not wipe the first.
    const started = performance.now();
    getSelectedText()
      .then((selected) => {
        if (captured.current) return;
        captured.current = selected.trim().length > 0;
        setText(selected);
      })
      .catch((reason) => {
        if (captured.current) return;
        setError(reason instanceof Error ? reason.message : String(reason));
        setText("");
      })
      .finally(() => setReadMs((previous) => previous ?? performance.now() - started));
  }, []);

  return { text, setText, error, readMs };
}
