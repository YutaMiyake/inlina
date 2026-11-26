export type SegmentKind = "unchanged" | "inserted" | "removed";

export interface Segment {
  kind: SegmentKind;
  text: string;
}

const CJK = /[　-〿぀-ヿ㐀-䶿一-鿿豈-﫿！-｠ｦ-ﾟ]/u;

/** Words and whitespace runs are tokens; CJK characters stand alone since they carry no spaces. */
export function tokenize(text: string): string[] {
  const tokens: string[] = [];
  let current = "";
  let currentIsSpace: boolean | undefined;

  for (const char of text) {
    if (CJK.test(char)) {
      if (current) tokens.push(current);
      tokens.push(char);
      current = "";
      currentIsSpace = undefined;
      continue;
    }
    const isSpace = /\s/u.test(char);
    if (current && currentIsSpace !== undefined && currentIsSpace !== isSpace) {
      tokens.push(current);
      current = "";
    }
    current += char;
    currentIsSpace = isSpace;
  }
  if (current) tokens.push(current);
  return tokens;
}

export function diff(original: string, revised: string): Segment[] {
  const a = tokenize(original);
  const b = tokenize(revised);

  // Longest common subsequence table, filled from the end.
  const lcs: number[][] = Array.from({ length: a.length + 1 }, () => new Array<number>(b.length + 1).fill(0));
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      lcs[i][j] = a[i] === b[j] ? lcs[i + 1][j + 1] + 1 : Math.max(lcs[i + 1][j], lcs[i][j + 1]);
    }
  }

  const segments: Segment[] = [];
  const push = (kind: SegmentKind, text: string) => {
    const last = segments[segments.length - 1];
    if (last?.kind === kind) last.text += text;
    else segments.push({ kind, text });
  };

  let i = 0;
  let j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] === b[j]) {
      push("unchanged", a[i]);
      i++;
      j++;
    } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
      push("removed", a[i++]);
    } else {
      push("inserted", b[j++]);
    }
  }
  while (i < a.length) push("removed", a[i++]);
  while (j < b.length) push("inserted", b[j++]);
  return segments;
}

/** Raycast markdown has no colours, so removals are struck through and insertions are bold. */
export function toMarkdown(segments: Segment[]): string {
  return segments
    .map(({ kind, text }) => {
      if (kind === "unchanged") return escapeMarkdown(text);
      const [, lead, core, trail] = /^(\s*)([\s\S]*?)(\s*)$/u.exec(text) ?? ["", "", text, ""];
      if (!core) return text;
      const body = escapeMarkdown(core);
      return lead + (kind === "removed" ? `~~${body}~~` : `**${body}**`) + trail;
    })
    .join("");
}

function escapeMarkdown(text: string): string {
  return text.replace(/([\\`*_~[\]#|<>])/gu, "\\$1");
}
