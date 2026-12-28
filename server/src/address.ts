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
