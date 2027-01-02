// Turns a sample's picture into the running sample, when asked. Nothing of
// the demo app loads before that.
document.addEventListener("click", (event) => {
  const button = event.target.closest(".lv-run");
  if (!button) return;
  const figure = button.closest(".lv-sample");
  const stage = figure.querySelector(".lv-stage");
  const running = stage.querySelector("iframe");
  if (running) {
    running.remove();
    button.textContent = "Run it here";
    return;
  }
  const scheme = document.body.getAttribute("data-md-color-scheme");
  const frame = document.createElement("iframe");
  frame.src = `${figure.dataset.sample}?theme=${scheme === "slate" ? "dark" : "light"}`;
  frame.title = `${figure.dataset.title}, running`;
  frame.style.height = `${figure.dataset.height}px`;
  stage.append(frame);
  button.textContent = "Back to the picture";
});
