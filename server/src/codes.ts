import { createHash, randomBytes, randomInt } from "node:crypto";

/** Short words that are easy to say in the gym, in any language. */
const words = [
  "BAR",
  "BENCH",
  "CHALK",
  "CURL",
  "DIP",
  "GRIP",
  "HANTEL",
  "IRON",
  "KABEL",
  "LIFT",
  "MATTE",
  "PLATE",
  "PRESS",
  "PULL",
  "RACK",
  "ROPE",
  "SATZ",
  "SCHEIBE",
  "SET",
  "SQUAT",
  "STANGE",
  "STEEL",
  "TORSO",
  "TRITT",
] as const;

/** `HANTEL-482719`. Six digits are too many to guess with the few tries the server allows. */
export function newCode(): string {
  return `${words[randomInt(words.length)]}-${String(randomInt(1_000_000)).padStart(6, "0")}`;
}

/** Accepts what people type: lower case, spaces, no hyphen. */
export function readCode(text: string): string | undefined {
  const match = /^([A-Z]+)[\s-]*(\d{3})\s?(\d{3})$/.exec(text.trim().toUpperCase());
  return match ? `${match[1]}-${match[2]}${match[3]}` : undefined;
}

export function newToken(): string {
  return randomBytes(32).toString("base64url");
}

/** The token has 256 random bits, so a fast hash is enough. */
export function hashToken(token: string): Buffer {
  return createHash("sha256").update(token).digest();
}
