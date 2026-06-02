# classification logic for links into groups

i am building a smart links grouper, that groups any web link according to certain rules i have.

1. AI Chat - all links from the domains https://chatgpt.com/, chat.openai.com, https://gemini.google.com/app, https://claude.ai/design, https://claude.ai/ should be grouped as AI Chat.
2. AI - all links that have other content not from above domains, and is related to AI. so the link titles, descriptions, keywords, other metadata, <article> etc. data can be checked to identify this.
3. Youtube - all youtube.com, youtu.be links. 
4. Google - all google.com, including subdomains such as mail.google.com and drive.google.com.
5. Civitai - all civitai.com, civitai.red links.
6. GitHub - all github.com links.
7. Twitter - all all Twitter/X links.
8. Svelte - all links with content about svelte, and/or sveltekit.
9. Design & Webdev - all links with content about css, tailwind, bootstrap, design, figma, ui, ux, component library, styling, responsive, webdev.

Here is a precisely defined, multi-layered classification logic.

We will use a **Phased Classification System** to ensure that the most specific and highest-priority categories are checked first.

---

The system should evaluate each incoming URL against these rules in 3 phases. As soon as a match is found in one phase, the grouping process moves to the next phase, and the link is assigned to that category. If no rule matches, it defaults to "Other."

### **Phase 1 - Explicit Domain Matching**

These rules rely purely on domain matching for maximum accuracy.

**Rule 1: AI Chat Group**
*   **Condition:** The URL's hostname (domain) must exactly match one of the following:
    *   `chatgpt.com`
    *   `openai.com` (if referring to chat interfaces)
    *   `gemini.google.com`
    *   `claude.ai`
*   **Action:** Group as **AI Chat**

**Rule 3: YouTube Group**
*   **Condition:** The URL's hostname must exactly match one of the following:
    *   `youtube.com`
    *   `youtu.be`
*   **Action:** Group as **Youtube**

**Rule 4: Google Group**
*   **Condition:** The URL's hostname must start with `google.` (e.g., `mail.google.com`, `drive.google.com`).
*   **Action:** Group as **Google**

**Rule 5: Civitai Group**
*   **Condition:** The URL's hostname must exactly match one of the following:
    *   `civitai.com`
    *   `civitai.red`
*   **Action:** Group as **Civitai**

**Rule 6: GitHub Group**
*   **Condition:** The URL's hostname must exactly match `github.com`.
*   **Action:** Group as **GitHub**

**Rule 7: Twitter/X Group**
*   **Condition:** The URL contains the host identifier for X (e.g., `twitter.com` or `x.com`).
*   **Action:** Group as **Twitter**

**Rule 8: Social Group**
* **Condition:** The URL's hostname must exactly match one of the following domains: `facebook.com`, `instagram.com`, `linkedin.com`.
* **Action:** Group as **Social**

---

### **Phase 2 - Content-Based Matching**

These rules require analyzing metadata, title, description, and body text content of the page/link preview.

**Rule 9: Svelte Group**
*   **Condition:** The link's **Title**, **Description**, or visible on-page **Keywords** must contain any of the following terms (case-insensitive):
    *   `svelte`
    *   `sveltekit`
*   **Action:** Group as **Svelte**

**Rule 10: Design & Webdev Group**
*   **Condition:** The link's **Title**, **Description**, or visible on-page **Keywords** must contain any of the following terms (case-insensitive):
    *   `css`
    *   `tailwind`
    *   `bootstrap`
    *   `design`
    *   `figma`
    *   `ui`
    *   `ux`
    *   `component library`
    *   `styling`
    *   `responsive`
    *   `webdev`
*   **Action:** Group as **Design & Webdev**

**Rule 11: General AI Group**
*   **Condition:** The link's **Title**, **Description**, or visible on-page **Keywords/Content Snippet** contains terms strongly associated with Artificial Intelligence (case-insensitive).
    *   **Trigger Terms Examples:** `AI`, `machine learning`, `neural network`, `LLM`, `GPT model`, `Generative AI`.
*   **Action:** Group as **AI**