# Fractal Lens Browser Extension

Side-load this Manifest V3 extension in Chrome, Brave, or Helium during v1.

1. Open `chrome://extensions`.
2. Enable Developer mode.
3. Click **Load unpacked**.
4. Select this `browser-extension` folder.

The extension communicates only through the app URL scheme:

```text
fractallens://add?url=...&title=...&description=...&thumbnail=...&group=...&quick=true
```

Groups are stored inside extension storage. They intentionally do not sync from the app in v1.
