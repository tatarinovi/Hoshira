const dialog = document.querySelector("dialog");
if (dialog.showModal) {
  for (const link of document.querySelectorAll(".preview")) {
    link.addEventListener("click", event => {
      if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      dialog.showModal();
    });
  }
  dialog.addEventListener("click", event => {
    if (event.target === dialog) dialog.close();
  });
}

const button = document.querySelector("#copy");
if (navigator.clipboard?.writeText) {
  button.hidden = false;
  const commands = document.querySelector("code");
  let reset;
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(commands.textContent);
      button.textContent = "Скопировано";
    } catch {
      window.getSelection()?.selectAllChildren(commands);
      button.textContent = "Нажмите Ctrl+C";
    }
    clearTimeout(reset);
    reset = setTimeout(() => { button.textContent = "Скопировать"; }, 2800);
  });
}
