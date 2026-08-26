# sammasak.github.io

Personal technical blog: **"Own the Whole Stack"** — Rust, NixOS, k3s, WASM, local-first.
Static site built with [Zola](https://www.getzola.org/), served by GitHub Pages from the
`gh-pages` branch. No GitHub Actions: builds happen locally, deploys are a single push.

## Layout

- `content/` — published pages. `posts/` for standalone posts, `series/<name>/` for
  ordered chapters (`weight` = chapter number).
- `drafts/` — the collection ground, never built. One folder per post idea:
  - `sources.md` — "Mine" (repo paths, SHAs, vault links) and "Theirs" (videos/posts
    that seeded the idea — capture credits while you still remember them)
  - `notes.md` — the writing brief: hook, educational arc, how-to skeleton, timeline,
    opinion angles, inspiration links
  - `draft.md` — becomes the post; put credits in `[extra] inspiration` frontmatter,
    rendered automatically as an "Inspiration & further reading" aside

Every post follows the voice and post contract in `EDITORIAL.md` (teach one concept,
an opinionated my-take, a pinned reproducible how-to, credited inspirations).
- `templates/` + `sass/` — the "spartan" theme, ~120 lines of Tera + one stylesheet.
- `EDITORIAL.md` — series plan, posting order, red thread.

## Workflow

```
nix develop            # zola + just
just new <slug>        # capture an idea (10 seconds, go back to work)
# ...collect material into drafts/<slug>/ over days...
just serve             # preview at 127.0.0.1:1111
just promote <slug>    # drafts/<slug>/draft.md → content/posts/
just deploy            # zola build + force-push orphan commit to gh-pages
```

`gh-pages` always contains exactly one commit (orphan, force-pushed), so deploy history
never grows and no Actions minutes are ever consumed. Source and drafts live on `main`.

## Hosting rules

- This is the GitHub Pages **user site**; project sites shadow their subpaths.
  `/playground/...` and `/chat/...` are served by those repos — never create
  `content/playground/` or `content/chat/` here (they would be silently unreachable).
- Live demos embed with same-origin iframes:
  `<iframe src="/chat/egui/" loading="lazy">` — lazy so the wasm only fetches on scroll.
