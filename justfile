# sammasak.github.io — local build, zero GitHub Actions

repo := "git@github.com:sammasak/sammasak.github.io.git"

# live-preview at 127.0.0.1:1111 (drafts/ is never built)
serve:
    zola serve

build:
    zola build

# scaffold the collection ground for a new post idea
new slug:
    mkdir -p drafts/{{slug}}
    printf '# Sources — {{slug}}\n\n## Mine (repos, SHAs, vault)\n\n- \n\n## Theirs (videos/posts that seeded the idea)\n\n- \n' > drafts/{{slug}}/sources.md
    printf '+++\ntitle = "{{slug}}"\ndate = %s\ndraft = true\n\n[extra]\ninspiration = []\n+++\n\n' "$(date +%Y-%m-%d)" > drafts/{{slug}}/draft.md
    printf '# {{slug}}\n\n**Hook:** \n\n## What the reader learns\n\n## My take\n\n## How-to skeleton\n\n1. \n\n## Mined material\n\n## Inspiration & sources\n\n- \n' > drafts/{{slug}}/notes.md
    @echo "drafts/{{slug}}/ ready: sources.md (Mine/Theirs), notes.md (writing brief), draft.md (the post). Contract: EDITORIAL.md"

# move a finished draft into content; section = "posts" or "series/<name>"
promote slug section="posts":
    mv drafts/{{slug}}/draft.md content/{{section}}/$(date +%Y-%m-%d)-{{slug}}.md
    sed -i '/^draft = true$/d' content/{{section}}/$(date +%Y-%m-%d)-{{slug}}.md
    @echo "promoted to content/{{section}}/$(date +%Y-%m-%d)-{{slug}}.md — run 'just serve' to eyeball, then 'just deploy'"

# zero-Actions deploy: fresh orphan commit force-pushed → gh-pages stays at depth 1
deploy: build
    touch public/.nojekyll
    cd public && git init -q -b gh-pages && git add -A \
      && git commit -qm "deploy $(date -u +%Y-%m-%dT%H:%MZ)" \
      && git push -f {{repo}} gh-pages \
      && rm -rf .git
    @echo "live at https://sammasak.github.io in ~1 minute"
