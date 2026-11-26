export interface LLMConfig {
  baseURL: string;
  apiKey: string;
  model: string;
}

/** One chat completion against an OpenAI-compatible endpoint such as LiteLLM. */
export async function chat(config: LLMConfig, system: string, user: string, signal?: AbortSignal): Promise<string> {
  const url = `${config.baseURL.replace(/\/+$/u, "")}/chat/completions`;
  const response = await fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${config.apiKey}`,
    },
    body: JSON.stringify({
      model: config.model,
      temperature: 0.2,
      messages: [
        { role: "system", content: system },
        { role: "user", content: user },
      ],
    }),
    signal,
  });

  const body = await response.text();
  if (!response.ok) {
    let message = body.slice(0, 300);
    try {
      message = JSON.parse(body)?.error?.message ?? message;
    } catch {
      // Not JSON; keep the raw prefix.
    }
    throw new Error(`HTTP ${response.status}: ${message}`);
  }

  const content = JSON.parse(body)?.choices?.[0]?.message?.content;
  if (typeof content !== "string") {
    throw new Error("The response has no message content.");
  }
  return content;
}
