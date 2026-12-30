const LONGEST_WAIT = 60;
const MOST_TRIES = 4;
const BUSY = new Set([429, 509]);

const pause = (seconds: number) =>
  new Promise<void>((resolve) => setTimeout(resolve, seconds * 1000));

export async function patientFetch(url: string, wait = pause) {
  for (let tries = 1; ; tries++) {
    const response = await fetch(url);
    if (!BUSY.has(response.status) || tries === MOST_TRIES) return response;
    const asked = /in (\d+) seconds/.exec(await response.clone().text());
    const seconds = Number(asked?.[1] ?? 5) + 1;
    if (seconds > LONGEST_WAIT) return response;
    await wait(seconds);
  }
}
