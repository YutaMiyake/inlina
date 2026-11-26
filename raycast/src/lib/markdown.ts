/**
 * Everything shown in Raycast's markdown comes from the selection or the model, and either can carry
 * `![](https://…?q=secret)`, which Raycast would fetch. Escaping every markdown control character keeps
 * images, links and HTML inert.
 */
export function escape(text: string): string {
  return text.replace(/([\\`*_~[\]()#|<>!{}+\-.=:])/gu, "\\$1");
}

/** Escaped text that keeps its line breaks. */
export function paragraph(text: string): string {
  return text
    .split("\n")
    .map(escape)
    .join("  \n");
}

export function quote(text: string): string {
  return text
    .split("\n")
    .map((line) => `> ${escape(line)}`)
    .join("\n");
}

/** Escaped, on one line, for headings and list items. */
export function inline(text: string): string {
  return escape(text.replace(/\s*\n\s*/gu, " "));
}
