import { Icon } from "@raycast/api";

const TABLE: [string[], Icon][] = [
  [["correct", "grammar", "fix", "typo", "proofread", "添削", "校正"], Icon.CheckCircle],
  [["translate", "english", "japanese", "jp-en", "en-jp", "翻訳", "英訳", "和訳"], Icon.Globe],
  [["business", "formal", "professional", "polite", "丁寧", "敬語"], Icon.Building],
  [["casual", "friendly", "chat", "カジュアル"], Icon.SpeechBubble],
  [["short", "concise", "summar", "tl;dr", "要約", "短く"], Icon.ShortParagraph],
  [["expand", "elaborate", "longer", "詳しく"], Icon.Paragraph],
  [["rewrite", "rephrase", "improve", "clarity", "書き直"], Icon.Pencil],
  [["simple", "eli5", "easy", "やさし"], Icon.LightBulb],
  [["code", "commit", "review"], Icon.Code],
  [["mail", "email", "slack", "reply", "返信"], Icon.Envelope],
];

/** Same idea as inlina's PromptIcon: pick an icon from words in the prompt's name. */
export function iconFor(name: string): Icon {
  const lower = name.toLowerCase();
  return TABLE.find(([keys]) => keys.some((key) => lower.includes(key)))?.[1] ?? Icon.Stars;
}
