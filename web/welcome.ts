const SEEN_KEY = "seen-welcome";

export function setUpWelcome(dialog: HTMLDialogElement, opener: HTMLElement) {
  const steps = [...dialog.querySelectorAll("article")];
  const dots = dialog.querySelectorAll("i");
  const [back, next] = dialog.querySelectorAll("button");
  let current = 0;

  const show = (step: number) => {
    current = step;
    steps.forEach((article, i) => {
      article.hidden = i !== step;
      dots[i].classList.toggle("on", i === step);
    });
    back.textContent = step ? "Back" : "Skip";
    next.textContent = step < steps.length - 1 ? "Next" : "Get started";
  };
  const open = () => {
    show(0);
    dialog.showModal();
  };

  back.onclick = () => (current ? show(current - 1) : dialog.close());
  next.onclick = () =>
    current < steps.length - 1 ? show(current + 1) : dialog.close();
  dialog.onclose = () => localStorage.setItem(SEEN_KEY, "yes");
  opener.onclick = open;
  if (!localStorage.getItem(SEEN_KEY)) open();
}
