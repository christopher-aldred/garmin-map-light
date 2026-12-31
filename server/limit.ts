export function makeLimit(perMinute: number, now = Date.now) {
  let minute = 0;
  const requests = new Map<string, number>();
  return (caller: string) => {
    const current = Math.floor(now() / 60_000);
    if (current !== minute) requests.clear();
    minute = current;
    const count = (requests.get(caller) ?? 0) + 1;
    requests.set(caller, count);
    return count > perMinute;
  };
}
