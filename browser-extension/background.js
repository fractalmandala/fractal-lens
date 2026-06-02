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

chrome.runtime.onInstalled.addListener(async () => {
  const stored = await chrome.storage.local.get(["groups", "lastGroup"]);
  if (!stored.groups) {
    await chrome.storage.local.set({ groups: DEFAULT_GROUPS, lastGroup: "Other" });
  }
  await chrome.contextMenus.removeAll();
  chrome.contextMenus.create({
    id: "add",
    title: "Add to Fractal Lens...",
    contexts: ["page", "link"]
  });
  chrome.contextMenus.create({
    id: "quick-add",
    title: "Quick Add to last used group",
    contexts: ["page", "link"]
  });
});

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  const url = info.linkUrl || info.pageUrl || tab?.url || "";
  const title = tab?.title || "";
  const stored = await chrome.storage.local.get(["lastGroup"]);
  const group = stored.lastGroup || "Other";
  const quick = info.menuItemId === "quick-add";
  openFractalLens({ url, title, group, quick });
});

function openFractalLens({ url, title = "", description = "", thumbnail = "", group = "Other", quick = false }) {
  if (!url) return;
  const params = new URLSearchParams({
    url,
    title,
    description,
    thumbnail,
    group
  });
  if (quick) params.set("quick", "true");
  chrome.tabs.update({ url: `fractallens://add?${params.toString()}` }, () => {
    if (chrome.runtime.lastError) {
      chrome.tabs.create({ url: chrome.runtime.getURL("fallback.html") });
    }
  });
}
