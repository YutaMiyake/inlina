import { LocalStorage } from "@raycast/api";
import { randomUUID } from "node:crypto";
import { appendRecord, markReplaced, type HistoryRecord } from "./transform.ts";

const KEY = "history";

async function load(): Promise<HistoryRecord[]> {
  const raw = await LocalStorage.getItem<string>(KEY);
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

/** Logged quietly for later use; there is no screen for it yet. */
export async function recordTransform(entry: Omit<HistoryRecord, "id" | "createdAt" | "replaced">): Promise<string> {
  const record: HistoryRecord = { id: randomUUID(), createdAt: new Date().toISOString(), replaced: false, ...entry };
  await LocalStorage.setItem(KEY, JSON.stringify(appendRecord(await load(), record)));
  return record.id;
}

export async function recordReplaced(id: string): Promise<void> {
  await LocalStorage.setItem(KEY, JSON.stringify(markReplaced(await load(), id)));
}
