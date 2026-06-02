const DEFAULT_GROUPS = [
  "AI",
  "Design & Webdev",
  "Svelte",
  "YouTube",
  "GitHub",
  "Google",
  "Civitai",
  "AI Chat",
  "Twitter",
  "Starred",
  "Other"
];

let activeTab = null;

document.addEventListener("DOMContentLoaded", async () => {
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  activeTab = tab;
  document.getElementById("title").textContent = tab?.title || "Current page";
  document.getElementById("url").textContent = tab?.url || "";
  await hydrateGroups();
  document.getElementById("quickAdd").addEventListener("click", () => add(true));
  document.getElementById("add").addEventListener("click", () => add(false));
  document.getElementById("openApp").addEventListener("click", openApp);
  document.getElementById("saveGroups").addEventListener("click", saveGroups);
});

async function hydrateGroups() {
  const stored = await chrome.storage.local.get(["groups", "lastGroup"]);
  const groups = stored.groups || DEFAULT_GROUPS;
  const select = document.getElementById("group");
  select.replaceChildren(...groups.map(group => {
    const option = document.createElement("option");
    option.value = group;
    option.textContent = group;
    option.selected = group === (stored.lastGroup || "Other");
    return option;
  }));
  document.getElementById("groupsText").value = groups.join("\n");
}

async function saveGroups() {
  const groups = document.getElementById("groupsText").value
    .split("\n")
    .map(value => value.trim())
    .filter(Boolean);
  await chrome.storage.local.set({ groups: groups.length ? groups : DEFAULT_GROUPS });
  await hydrateGroups();
  status("Saved extension groups");
}

async function add(quick) {
  const group = document.getElementById("group").value || "Other";
  await chrome.storage.local.set({ lastGroup: group });
  openFractalLens({
    url: activeTab?.url || "",
    title: activeTab?.title || "",
    group,
    quick
  });
  status(quick ? "Quick Add sent" : "Opening Fractal Lens");
}

function openApp() {
  openFractalLens({ url: activeTab?.url || "", title: activeTab?.title || "", group: "Other", quick: false });
}

function openFractalLens({ url, title = "", description = "", thumbnail = "", group = "Other", quick = false }) {
  if (!url) {
    status("No page URL available");
    return;
  }
  const params = new URLSearchParams({ url, title, description, thumbnail, group });
  if (quick) params.set("quick", "true");
  chrome.tabs.update({ url: `fractallens://add?${params.toString()}` }, () => {
    if (chrome.runtime.lastError) {
      chrome.tabs.create({ url: chrome.runtime.getURL("fallback.html") });
    }
  });
}

function status(message) {
  document.getElementById("status").textContent = message;
}
