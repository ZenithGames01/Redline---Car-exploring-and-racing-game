const playButton = document.getElementById("play");
const installButton = document.createElement("button");
installButton.type = "button";
installButton.textContent = "Install REDLINE";
installButton.hidden = true;
playButton.after(" ", installButton);

const offlineStatus = document.createElement("p");
offlineStatus.setAttribute("role", "status");
installButton.after(offlineStatus);

let installPrompt;
window.addEventListener("beforeinstallprompt", event => {
  event.preventDefault();
  installPrompt = event;
  installButton.hidden = false;
});

installButton.addEventListener("click", async () => {
  if (!installPrompt) return;
  const prompt = installPrompt;
  installPrompt = null;
  installButton.hidden = true;
  try {
    await prompt.prompt();
  } catch {
    offlineStatus.textContent = "You can also install REDLINE from the Chrome menu.";
  }
});

window.addEventListener("appinstalled", () => {
  installPrompt = null;
  installButton.hidden = true;
});

if ("serviceWorker" in navigator) {
  offlineStatus.textContent = "Preparing offline play…";
  navigator.serviceWorker.register("./offline-worker.js", { updateViaCache: "none" })
    .then(registration => {
      const watchInstall = worker => {
        if (!worker) return;
        worker.addEventListener("statechange", () => {
          if (worker.state === "redundant" && !registration.active) {
            offlineStatus.textContent = "Offline setup failed. Reload while online to retry.";
          }
        });
      };
      watchInstall(registration.installing);
      registration.addEventListener("updatefound", () => watchInstall(registration.installing));
      return navigator.serviceWorker.ready;
    })
    .then(() => {
      offlineStatus.textContent = "Ready for offline play.";
    })
    .catch(() => {
      offlineStatus.textContent = "Offline setup is unavailable. You can still play online.";
    });
}
