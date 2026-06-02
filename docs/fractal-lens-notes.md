# raw notes on building notes function into fractal lens app

each new feature/functionality layer onto the fractal lens app will be called a "kosha", from the Sanskrit word "kosha" meaning layer or covering or sheath. this doc is about a notes kosha on the fractal lens app.

adds ability to write, edit, view, store, manage, markdown documents.

## features i want
- markdown documents to use YAML frontmatter of field "title", "about", and "tags". sample frontmatter:
```markdown
---
title: this is a sample title
about: about showing example of YAML frontmatter
tags:
	- random
	- svelte
---
```

- markdown sections/panels/surfaces to use same color tokens as existing set, be in same theme.
- follow same standards on font size, icon size, paddings, layouts, margins, gaps, etc.

## user flows

### initiate notes in app
