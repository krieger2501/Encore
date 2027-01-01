import { createPrivateKey, type KeyObject, sign } from "node:crypto";
import { connect, constants } from "node:http2";

/** Texts are in the app, in the language of the iPhone. Here are only their names and what goes into them. */
export type Notice = {
  title: { key: string; args: string[] };
  body: { key: string; args: string[] } | string;
  /** Opens this crew. */
  crew: string;
  /** A newer notice with the same name takes the place of the older one. */
  name: string;
};

export type Address = { token: string; isSandbox: boolean };

/** `elsewhere` means that Apple does not know this address on the server it was sent to. */
export type Delivery = "sent" | "gone" | "elsewhere" | "failed";
export type Push = (to: Address, notice: Notice) => Promise<Delivery>;

const servers = { live: "https://api.push.apple.com", sandbox: "https://api.sandbox.push.apple.com" };
/** Apple refuses proofs older than an hour, and new ones more often than every 20 minutes. */
const proofSeconds = 45 * 60;
const hours = 12;

export const readKey = (text: string): KeyObject => createPrivateKey(Buffer.from(text, "base64"));

/**
 * Sends notices through Apple.
 * @param app Team and bundle identifier.
 */
export function createPush(key: KeyObject, keyID: string, app: string, origins = servers): Push {
  const dot = app.indexOf(".");
  const [team, topic] = [app.slice(0, dot), app.slice(dot + 1)];
  let proof = { text: "", at: 0 };

  const currentProof = () => {
    const now = Math.floor(Date.now() / 1000);
    if (now - proof.at < proofSeconds) return proof.text;
    const text = `${part({ alg: "ES256", kid: keyID })}.${part({ iss: team, iat: now })}`;
    const signature = sign("sha256", Buffer.from(text), { key, dsaEncoding: "ieee-p1363" }).toString("base64url");
    proof = { text: `${text}.${signature}`, at: now };
    return proof.text;
  };

  return async (to, notice) => {
    const answer = await post(
      to.isSandbox ? origins.sandbox : origins.live,
      {
        [constants.HTTP2_HEADER_METHOD]: "POST",
        [constants.HTTP2_HEADER_PATH]: `/3/device/${to.token}`,
        authorization: `bearer ${currentProof()}`,
        "apns-topic": topic,
        "apns-push-type": "alert",
        "apns-collapse-id": notice.name,
        "apns-expiration": String(Math.floor(Date.now() / 1000) + hours * 3600),
      },
      JSON.stringify(payload(notice)),
    );
    if (answer.status === 200) return "sent";
    if (answer.status === 410) return "gone";
    if (answer.reason === "BadDeviceToken") return "elsewhere";
    console.error(`Apple refused a notice: ${answer.status} ${answer.reason}`);
    return "failed";
  };
}

const part = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");

/** No sound, and no number on the icon. Nobody should have to look. */
const payload = ({ title, body, crew }: Notice) => ({
  aps: {
    alert: {
      "title-loc-key": title.key,
      "title-loc-args": title.args,
      ...(typeof body === "string" ? { body } : { "loc-key": body.key, "loc-args": body.args }),
    },
  },
  crew,
});

/** One connection per call. There are only a few notices a day. */
function post(origin: string, headers: Record<string, string>, body: string) {
  return new Promise<{ status: number; reason: string }>((resolve, reject) => {
    const session = connect(origin);
    const fail = (error: Error) => {
      session.destroy();
      reject(error);
    };
    session.on("error", fail);
    const request = session.request(headers);
    request.setTimeout(10_000, () => fail(new Error("Apple does not answer")));
    let [status, text] = [0, ""];
    request.setEncoding("utf8");
    request.on("response", (answer) => {
      status = Number(answer[constants.HTTP2_HEADER_STATUS]);
    });
    request.on("data", (chunk: string) => {
      text += chunk;
    });
    request.on("error", fail);
    request.on("end", () => {
      session.close();
      const reason = /"reason"\s*:\s*"(\w+)"/.exec(text)?.[1] ?? "";
      resolve({ status, reason });
    });
    request.end(body);
  });
}
