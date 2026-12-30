const FALLBACK_MILLIS = 200;

const loader = document.querySelector<HTMLDialogElement>("#loading");
loader?.addEventListener("cancel", (event) => event.preventDefault());

export const nextPaint = () =>
  new Promise<void>((resolve) => {
    requestAnimationFrame(() => setTimeout(resolve));
    setTimeout(resolve, FALLBACK_MILLIS);
  });

export async function showStep(text: string) {
  const step = loader?.querySelector("[role=status]");
  if (step) step.textContent = text;
  await nextPaint();
}

export async function whileLoading(work: () => Promise<void>) {
  loader?.showModal();
  try {
    await work();
  } finally {
    loader?.close();
  }
}
