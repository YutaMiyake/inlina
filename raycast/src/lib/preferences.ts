import { getPreferenceValues } from "@raycast/api";

export interface Preferences {
  baseURL: string;
  apiKey: string;
  model: string;
  saveHistory: boolean;
}

export function preferences(): Preferences {
  return getPreferenceValues<Preferences>();
}
