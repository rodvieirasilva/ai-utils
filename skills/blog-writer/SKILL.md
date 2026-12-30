---
name: blog-writer
description: Write posts and project pages for Rodrigo's technical blog (rodvieirasilva.github.io) - decide whether a topic becomes a post, a project, or both; tell the history behind a project or AI session in first person; cross-link the site; add images and Mermaid diagrams; and keep EN + PT-BR in sync. Use when asked to write, draft or publish a blog post, a project write-up, a "back in time" retro, a homelab note, or a lesson learned from an AI coding session.
---

# blog-writer

The personal blog at `~/dev/rodvieirasilva.github.io` is a Marmite static site
with two content streams: **posts** (the story) and **projects** (the catalog).
This skill decides what to write, in what voice, and how to link and verify it.

Read the blog's own `AGENTS.md` first - it is the source of truth for stack,
frontmatter, bilingual rules, slugs and `mise` tasks. This skill adds the
editorial layer on top of those mechanics.

## 1. Decide what to write

Ask: *is there a durable thing, or only a moment?*

| The subject is... | Write |
| :--- | :--- |
| A thing that now exists and can be catalogued (repo, app, tool, service, homelab node, open-source PR) | **Project page + post** (the project is the home, the post is its history) |
| A session, experiment, failure, decision, study note, opinion, or "back in time" retro | **Post only** |
| An existing project that just got a big update | Refresh the project page, write a **new post**, link them both ways |
| A topic with no artifact at all (a concept, a book, an MBA thesis summary) | **Post only**, link to related projects/posts when they exist |

Rules:
- **If you write a project, write its post too.** Never ship a project page
  alone unless the user explicitly asks for a catalog entry only.
- **Not every post becomes a project.** Only create a project when there is a
  real artifact worth listing. Do not mix project write-ups into
  `posts.html` / `archive.html`; projects live in `content/projects/`.
- Check first: does the project page already exist? `ls content/projects/` and
  grep the slug. Reuse and extend instead of duplicating.

## 2. Gather the story before writing

A post is only as good as its material. Mine, in this order:
1. `git log --oneline`, old commits, and the first commit of the repo (for
   "back in time" posts, read the oldest code, not just the final one). Keep
   the SHA of every commit that marks a turning point as you read - you will
   cite them later (section 5).
2. `README.md`, `AGENTS.md`, `RELEASE.md`, issues and merged PRs of the project.
   Note the PR number/URL of each change you plan to describe.
3. The session notes or AI conversation that produced the work - what was
   tried, what failed, what the AI suggested, what was rejected and why.
4. The user's own words: ask for the moments that stuck ("what surprised you?",
   "what broke and how did you find it?").
5. The rest of the site: related posts, project pages, resume entries and
   open-source contributions (see section 5) so the story lands connected.

Never invent facts. If a detail is missing, ask or leave it out.

### Session logs are private source material

Logs, `.env` files, DHCP tables and terminal history are full of things that
must never reach a public post. When mining them, redact or paraphrase:

- **Secrets:** tokens, API keys, passwords, webhook signing secrets, session
  strings, private keys, cookies, bearer headers.
- **MAC addresses** and anything that identifies hardware: serials, IMEI,
  Android device ids.
- **Personal ids:** CPF/CNPJ, phone numbers, private e-mail addresses, home
  address, chat ids, customer or employer data.
- **Network internals:** use documentation placeholders instead of real
  addresses - `192.0.2.10` (RFC 5737), `example.local`, `<resolved-ip>`.

Quoting a review comment or a commit message is fine - it is already public.
Quoting the private conversation that produced it is not. Before finishing,
re-read the post and ask of every number, path and name: *was this ever
private?*

## 3. Write the post - the history-teller

Posts are written **by Rodrigo, in first person**: *my homelab*, *my project*,
*I finally got it working*. They are not a changelog and not a tutorial dump -
they are the story of how something came to be.

### Title = the story, and almost clickbait

The title is the first sentence of the history, not a commit message. Name the
thing lived - where, with what, what happened - and make it tempting. A reader
scrolling should feel a small pull: curiosity, surprise, a promise of a payoff.

| Too technical (avoid) | History title (prefer) |
| :--- | :--- |
| Merging Private Webhook Callbacks into telegram-mcp | How I Brought Telegram into My Homelab with MCP |
| Migrating DNS and DHCP to AdGuard Home | Moving My Homelab from a DragonBoard to a Phone |
| Implementing FTS5 + RRF Hybrid Search | Searching 1.2M Messages in a Second |
| Refactoring Many Equations from Angular to React | Rewriting a Math App I Built Years Ago |

Rules:
- Prefer "How I ...", a scene, or a stake ("from X to Y") over
  "Implementing/Merging/Refactoring <thing>".
- Add one hook ingredient when honest: a number ("1.2M messages"), a twist
  ("- and I had to delete almost all of it"), a stake ("before it went
  public"), or a surprise ("the part that finally worked").
- Never lie: the post must deliver exactly the payoff the title promises.
- One idea, specific, no acronym pile-ups: `MCP` or `SQLite` is fine when it
  is the point; three of them in a row is not.
- Keep the project or place when it is part of the story ("in My Homelab",
  "for the Blog", "on the Phone").
- The PT-BR title is rewritten naturally, with the same meaning, hook and
  restraint - never a literal translation of the EN one.
- The slug stays short and descriptive, independent of the title wording.

### The first lines are the hook

The cold open must earn the next paragraph. In the first 1-3 lines put the
sharpest thing you have - the moment, the number, the mistake, the surprise -
before any context or setup. Then zoom out and explain.

- Good: "I almost published my own private chats. It started with a tempting
  idea: let my agent read how I write..."
- Weak: "In this post I will describe how I configured an MCP server and
  updated a skill."

No preamble, no "in this post I will", no definition of the topic. The same
hook is rewritten in PT-BR, not translated word by word.

**Voice:** excited and happy, technical but passionate. You may open with a
scene, a question, or the moment it clicked. Celebrate the win, admit the
struggle, explain the reasoning. Brazilian Portuguese version must be idiomatic
PT-BR (never a literal translation).

### Rodrigo's style (learned from his own writing)

His messages and posts share a consistent fingerprint. Write the EN post in
this voice, and mirror it in PT-BR:

- **Starts from a lived moment**, not a definition - the concrete scene first,
  the explanation after.
- **Candid about the struggle**: admits confusion, mistakes and dead ends
  before the payoff.
- **Curious about the why, not just the how**: likes the economic, historical
  or human angle behind a tool.
- **Sharp, fair critique**: disagrees with an argument, never with a person.
- **Warm and generous**: celebrates others' wins, thanks people by name, asks
  how a group is feeling.
- **Numbers and trade-offs over adjectives**: "3x mais rápido", "11 minutos
  contra 21", "~30-50ms" - measure, then claim.
- **Self-deprecating humor**: laughs at his own detours.

Don't caricature him: no slang in every sentence. A post keeps one or two of
these traits per section, in a natural editorial voice.

**Shape (adapt, don't pad):**
1. **Cold open** - the moment, the problem, or the surprise.
2. **Where this came from** - the older post/project it continues (link it).
3. **The problem** - why it mattered.
4. **The attempts** - the heart of the post: what was tried, what broke, what
   the AI session suggested, what was rejected, how it was found. Tie each
   attempt to its commit or PR when it exists.
5. **The technical deep dive** - one or more sections with code, diagrams,
   prints, numbers and trade-offs.
6. **What I learned** - the lessons that generalize.
7. **What's next** - honest next steps.
8. **Landing** - link the project page, related posts, resume entry.

**Length:** current posts are too short - aim for a real narrative, roughly
900-2000 words per language depending on the subject. Every section must carry
a fact, a decision, a failure or a lesson; cut filler, not detail.

## 4. Write the project page - the seller perspective

The project page is the home: what it is, what it does, who it is for, why it
is good. Sell it, but keep the technical substance:
- One strong opening paragraph (what it is and the problem it solves).
- "What it does" bullets with the real features, not marketing adjectives.
- A short "Under the hood" block: stack, architecture, notable constraints.
- Links: repository, live/home URL, technologies, optional badge.
- A `## Related Post` / `## Artigo Relacionado` section linking the post(s).

Keep it catalog-clean: the project page should stay readable in the projects
list, the post carries the long story.

## 5. Link everything (required)

Both the post and the project page must be densely linkable, and links must
match the language of the page.

Internal links:
- **If you name it, link it.** Every project, post or page named in the prose
  - including in a throwaway clause like "rewriting the TCC and Xdevolution
  posts" - must link to its page. A bare name in the body is a bug, not a
  style choice. Before finishing, grep the body for the names of every
  existing post and project and confirm each occurrence has a link.
- Related older posts (`posts-<slug>.html`) and sibling projects
  (`projects-<slug>.html` / `projects-<slug>-pt.html`).
- The matching project page from the post, and the post from the project.
- Resume (`resume.html` / `resume-pt.html`) when the work touches a job,
  education, award or open-source contribution; About when it touches an
  interest; Archive when the topic has a history.
- Re-read `content/resume.md`, `content/resume-pt.md`, `content/about.md`,
  `content/about-pt.md`, `seo/llms.txt` and the projects list before writing:
  find every existing page worth re-linking, and add reciprocal links there
  when the relation is real.
- Open-source contributions: if the post touches a merged PR or a project
  already listed in the resume, link both the project and the PR.

External links: the repo, the PR/issue, release tags, official docs, the tool
or library used, and the people/institutions involved. Prefer stable URLs.

### Cite the evidence: commits, PRs and releases

The repos change a lot, so a claim like "the parser got 10x faster" or "this
was the first version" is only traceable if the post points at the exact
commit. Cite commits whenever the post describes a concrete change:

- Name the short SHA inline as code and link it: [`a1b2c3d`](https://github.com/<owner>/<repo>/commit/<full-sha>)
  - never dump the full 40-char hash in the prose.
- Prefer the **PR** as the main link when the change went through review (it
  keeps the discussion and is stable across rebases), and add the commit link
  for the exact diff when it matters.
- Link the **release tag** when you mention a version ("merged in v3.5.17"),
  and the **first commit** in "back in time" posts.
- One or two anchors per turning point is enough - do not cite every commit,
  only the ones that back a claim or mark a before/after.
- Verify each link resolves before finishing: commits disappear after a
  force-push or history rewrite. If it is gone, link the PR or tag instead,
  or cite `a1b2c3d` + the date without a URL.
- For a repo with no public remote, quote the short SHA and date without a
  URL, and say it is local.
- Same rule for the project page: its `repo_url` plus the PR/commit of the
  key feature when the page mentions one.

Slug cheat sheet: posts are `posts-<slug>.html`, projects are
`projects-<slug>.html` (`-pt` for the Portuguese project page). The build runs
`--check-internal-links true`, so a broken link fails `mise run build`.

## 6. Visuals

A technical post should not be a wall of text. Mix, as appropriate:
- **Prints and photos:** screenshots of the UI, terminal output, the phone, the
  hardware. Store them in `static/posts/<slug>/` and reference them with
  relative paths.
- **Mermaid diagrams:** flowcharts, sequence diagrams, ER diagrams, timelines
  and state machines. Use a ` ```mermaid ` fence **and** set
  `extra: mermaid: true` in the frontmatter (the template loads Mermaid only
  for those posts; `static/vendor/mermaid.min.js` is vendored locally). Keep
  diagrams small and readable, with real labels from the story.

  **Size it for a phone.** Marmite renders Mermaid to an inline SVG at its
  intrinsic size, so a wide diagram is clipped and a tall one eats the screen
  unless the CSS constrains it:

  - Keep labels short (`register callback`, not a full URL on one edge).
  - Wrap the output in a scrollable, responsive container (`.mermaid-diagram`
    in `static/blue-romantic.css`): `overflow-x: auto` on the wrapper,
    `width: 100%; height: auto; min-width: 560px` on the `svg`.
  - Check it at 390px: the wrapper must scroll horizontally, never clip, and
    the SVG height must stay proportional (measure `box.scrollWidth` vs
    `svg.getBoundingClientRect()` with Playwright if unsure).
  - Prefer a sequence/flowchart that fits ~5 participants or nodes; split a
    big diagram into two small ones.
- **Tables** for comparisons, matrices, before/after.
- **Code blocks** with a language tag, trimmed to the essential lines.
- **Blockquotes** for the key decision, a quote from a review, or a lesson.
- **Math** (optional): `extra: math: true` when the post needs formulas.

Every post needs a social image: use an image from the body, or run
`mise run covers` and set `extra.image: static/posts/covers/posts-<slug>.png`.
Never leave it to the fallback og-card.

## 7. Bilingual, always paired

Write EN and PT-BR together, as a pair, in the same change:
- Posts: `content/YYYY-MM-DD-<en-slug>.md` + `content/YYYY-MM-DD-<pt-slug>.md`
  (PT gets `translates: posts-<en-slug>`).
- Projects: `content/projects/YYYY-MM-DD-<slug>.md` +
  `content/projects/YYYY-MM-DD-<slug>-pt.md` (PT gets
  `translates: projects-<slug>`).
- Keep both versions equivalent in content, images, diagrams and links, each
  pointing at its own language's slugs.
- PT-BR must sound native: avoid calques like *casos de borda*, *portão
  estrito*, *salvamento offline*, *guarda contra*.

## 8. Frontmatter templates

Post:
```yaml
---
language: en
stream: posts
title: "The Post Title"
slug: my-post-slug
date: YYYY-MM-DD
extra:
  image: static/posts/covers/posts-my-post-slug.png
  mermaid: true          # only when the post has a Mermaid diagram
translates: posts-my-post-slug   # PT file only
tags: rust, linux, android, homelab
description: One or two sentences that sell the story.
---
```

Project:
```yaml
---
title: Project Name
slug: my-project
date: YYYY-MM-DD
language: en
translates: projects-my-project   # PT file only
tags: rust, cli, android
description: Concise summary without unescaped quotes.
extra:
  language: Rust
  repo_url: https://github.com/rodvieirasilva/my-project
  image: static/projects/my-project.png
  technologies: ["Rust", "SQLite"]
  featured: false
---
```
Featured rules, pagination priority and the top-6 order assertion live in the
blog `AGENTS.md` - follow them exactly if you touch `featured`.

## 9. Verify

In the blog repo:
```bash
mise run build          # internal links, Marmite build
mise run test           # unit/SEO + Playwright E2E + WCAG
mise run gitleaks       # 0 leaks
```
Fix every broken link, missing og image or console warning before finishing.
Check version numbers like `v1.2.3` in the built HTML - Marmite's dot-digit
preprocessor can mangle them in raw template text; inline code is safer.

## Checklist

- [ ] Decided: post only, project + post, or project refresh - and said why.
- [ ] Mined git history, README, PRs and the AI session notes for real material.
- [ ] Title tells the history ("How I ...", a scene, from X to Y), not the change ("Merging ... into ..."), and is tempting without lying.
- [ ] First 1-3 lines hook with the sharpest moment, number or twist - no preamble.
- [ ] Post is a first-person history, not a changelog; excited, technical, honest,
      and in his voice (lived moment, candid struggle, warm, measured claims).
- [ ] Project page (if any) sells the thing and links its post.
- [ ] Every related page re-linked: older posts, projects, resume, about,
      open-source PRs, llms.txt - with reciprocal links where real.
- [ ] Every project/post named in the prose is linked (grep the body for known names) - a bare name is a bug.
- [ ] External links: repo, PR, release, docs.
- [ ] Every described change is anchored: short SHA linked to its commit,
      and/or the PR and release tag; links verified (nothing force-pushed away).
- [ ] Visuals: image(s) and/or Mermaid, plus a social cover.
- [ ] Mermaid readable at 390px: short labels, horizontal scroll, proportional
      height (not a giant clipped SVG).
- [ ] No leak: secrets, MAC addresses, personal ids, private e-mails, real
      network internals or customer data - placeholders where needed.
- [ ] EN and PT-BR written together, idiomatic PT, correct slugs and
      `translates`.
- [ ] `mise run build && mise run test && mise run gitleaks` pass.
