import { createHash } from "node:crypto";
import { readCode } from "./codes.ts";

/**
 * What a link to a crew shows in the browser, if the app did not open by itself. It never looks the code up: messengers
 * fetch every link for a preview, and nobody should learn here whether a code exists.
 */
export function invitationPage(text: string, languages = ""): { html: string; status: 200 | 404 } {
  const words = /^\s*de\b/i.test(languages) ? german : english;
  const code = readCode(text);
  // Only letters, digits and a hyphen are left, so nothing has to be escaped.
  const body = code
    ? `<h1>${words.invited}</h1><p>${words.open}</p><a href="encore://join/${code}">${words.button}</a>
<section><small>${words.code}</small><strong>${code.replace("-", " ")}</strong></section><p>${words.without}</p>`
    : `<h1>${words.broken}</h1><p>${words.again}</p>`;
  return {
    status: code ? 200 : 404,
    html: `<!doctype html>
<html lang="${words.language}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta name="robots" content="noindex"><title>Encore</title><style>${style}</style></head><body><main>${body}</main></body></html>`,
  };
}

/** Tells iOS that links to `/join/` belong to the app. Needs the paid developer account. */
export const linkedApp = (app: string) => ({
  applinks: { details: [{ appIDs: [app], components: [{ "/": "/join/*" }] }] },
});

const german = {
  language: "de",
  invited: "Du bist eingeladen",
  open: "Öffne die Einladung auf deinem iPhone in Encore.",
  button: "In Encore öffnen",
  code: "Oder tippe in Encore unter Crew diesen Code ein",
  without: "Noch kein Encore? Die App ist noch nicht im App Store. Frag die Person, die dich eingeladen hat.",
  broken: "Dieser Link ist nicht vollständig",
  again: "Lass dir die Einladung noch einmal schicken.",
};

const english: typeof german = {
  language: "en",
  invited: "You are invited",
  open: "Open the invitation in Encore on your iPhone.",
  button: "Open in Encore",
  code: "Or type this code in Encore, under Crew",
  without: "No Encore yet? The app is not in the App Store so far. Ask the person who invited you.",
  broken: "This link is not complete",
  again: "Ask for the invitation once more.",
};

const style = `
:root{color-scheme:light dark;--ground:#E4E7EA;--ink:#15181C;--quiet:#4A525B;--feature:#15181C}
@media(prefers-color-scheme:dark){:root{--ground:#15181C;--ink:#FFFFFF;--quiet:#C3CBD3;--feature:#3A434D}}
body{margin:0;background:var(--ground);color:var(--ink);font:500 17px/1.4 system-ui,sans-serif}
main{box-sizing:border-box;max-width:430px;margin:auto;padding:64px 20px 40px}
h1{margin:0 0 12px;font-size:44px;line-height:1.05;font-weight:850;letter-spacing:-1px}
p{margin:0;color:var(--quiet)}
a{display:block;margin:28px 0 12px;padding:19px;border-radius:20px;background:#FFC81F;color:#15181C;font-size:18px;font-weight:850;line-height:22px;text-align:center;text-decoration:none}
section{margin-bottom:20px;padding:20px 16px;border-radius:20px;background:var(--feature);color:#FFFFFF;text-align:center}
small{display:block;color:#C3CBD3;font-size:14px}
strong{display:block;margin-top:8px;font-size:36px;line-height:40px;font-weight:850}
`;

/** Nothing but its own style may load. */
export const pagePolicy = `default-src 'none'; style-src 'sha256-${createHash("sha256").update(style).digest("base64")}'; frame-ancestors 'none'`;
