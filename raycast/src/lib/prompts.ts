import { LocalStorage } from "@raycast/api";
import { execFile } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import { parseInlinaPrompts, type Prompt } from "./transform.ts";

const KEY = "prompts";
const INLINA_PLIST = join(homedir(), "Library/Preferences/com.inlina.app.plist");

export async function loadPrompts(): Promise<Prompt[] | undefined> {
  const raw = await LocalStorage.getItem<string>(KEY);
  if (raw === undefined) return undefined;
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

export async function savePrompts(prompts: Prompt[]): Promise<void> {
  await LocalStorage.setItem(KEY, JSON.stringify(prompts));
}

/** Reads the prompts inlina keeps in its UserDefaults; empty when inlina is not installed. */
export async function readInlinaPrompts(): Promise<Prompt[]> {
  try {
    const { stdout } = await promisify(execFile)("/usr/bin/plutil", [
      "-extract",
      "inlina_customPrompts",
      "raw",
      "-o",
      "-",
      INLINA_PLIST,
    ]);
    return parseInlinaPrompts(Buffer.from(stdout.trim(), "base64").toString("utf8"));
  } catch {
    return [];
  }
}
