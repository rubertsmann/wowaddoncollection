# Test commands for every open check

Status: verifying | Dev build only | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Prepares every open in-game check with one command. The whole list: [docs/test-commands.md](../../docs/test-commands.md).

## How to use
- `/ggd tests`: all features. `/ggd testshop`: the checks of one feature. `/ggd testshop 4`: prepares check 4 and says what
  to look at; again for its next variant. `/ggd test 203 4` does the same by feature id.
- `/ggd next`: the next open check. `/ggd ok`, `/ggd fail <what was wrong>`: keeps the result.

## Adding a check
1. Write it as an open checkbox in the feature's `verify.md`.
2. Add a line to its block in `tools/test_commands.txt` (`N | setup | needs`; the format is explained at the top of the file).
3. Run `python tools/test_commands.py`. The suite fails while a check has no line or the generated files are old.

## Limits
- The setups run offline against a stand-in for the game; what they look like is checked only in the game.
- Results stay in the dev build's saved variables; ticking `verify.md` is done by hand.

## Changelog line
- none (nothing for players)
