import { isIPv6 } from "node:net";

/**
 * Where a call really comes from.
 *
 * Anybody can send an X-Forwarded-For header, so it only counts if the proxy itself is calling. The proxy adds the
 * address it saw at the end, everything before that could be made up.
 */
export function callerAddress(peer: string, forwardedFor: string | undefined, trustedProxy: string): string {
  // Node writes IPv4 addresses like this when it listens on both.
  const address = peer.replace(/^::ffff:/, "");
  if (!trustedProxy || address !== trustedProxy) return address;
  return forwardedFor?.split(",").at(-1)?.trim() || address;
}

/**
 * What the limits count. One household gets a whole /64 of IPv6 addresses, so all of them together are one caller.
 */
export function limitKey(address: string): string {
  if (!isIPv6(address)) return address;
  const [head = "", tail] = address.toLowerCase().split("%")[0]!.split("::");
  const front = head ? head.split(":") : [];
  const back = tail ? tail.split(":") : [];
  const middle = tail === undefined ? [] : Array<string>(Math.max(0, 8 - front.length - back.length)).fill("0");
  const groups = [...front, ...middle, ...back].slice(0, 4).map((group) => group.replace(/^0+(?=.)/, ""));
  return `${groups.join(":")}::/64`;
}
