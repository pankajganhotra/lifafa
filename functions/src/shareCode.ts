import { randomInt } from "node:crypto";

// Crockford base32: no I, L, O or U, so codes read aloud or typed from a card don't get confused.
export const SHARE_CODE_ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
export const SHARE_CODE_LENGTH = 9;

export function newShareCode(): string {
  let out = "";
  for (let i = 0; i < SHARE_CODE_LENGTH; i++) out += SHARE_CODE_ALPHABET[randomInt(SHARE_CODE_ALPHABET.length)];
  return out;
}

export async function uniqueShareCode(isTaken: (code: string) => Promise<boolean>, gen = newShareCode): Promise<string> {
  for (let i = 0; i < 8; i++) {
    const code = gen();
    if (!(await isTaken(code))) return code;
  }
  throw new Error("Could not find a free share code");
}
