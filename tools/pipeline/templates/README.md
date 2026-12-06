# {{TITLE}}

{{NOTES}}

## Use
| Command | Effect |
|---|---|
| `/{{SLASH}}` | print the version |

## Development
- Tests: `luajit tests/run.lua` (in this folder).
- Into the game: `python tools/pipeline/deploy.py {{FOLDER}}` (from the repo root; `--watch` keeps copying) installs
  the dev build as `AddOns\{{NAME}}-Dev` (`/{{SLASH}}d`, `{{NAME}}DevDB`), next to the live `{{NAME}}`. Restart the game
  after a TOC change; Lua edits need a re-deploy and `/reload`.
- Release zip: `python tools/pipeline/build.py {{FOLDER}}` -> `dist/{{NAME}}-<version>.zip` (reproducible; what ships is
  `ship` in `tools/pipeline.json`). Releases follow `.claude/skills/release/SKILL.md`.
