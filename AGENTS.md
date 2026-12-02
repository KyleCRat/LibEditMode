# Library development

Preserve the LibStub family `LibEditMode-RPGBossBar-1.0` and the layout names
used by consumers as saved keys. Keep all files loaded by `embed.xml` at the
same implementation revision.

From the library root, run `stylua --check .` (2.5.2), `selene .` (0.31.0),
and `luac -p` on each Lua file using Lua 5.1. Format with
`stylua --verify .`. Use four spaces and separate multiline functions with a
blank line. Run `lua tests/layouts.lua PATH/TO/LibStub.lua` for layout and
load-order coverage. Append paths to older embeds to exercise upgrades in both
directions. The file `tests/button.lua` is an in-game example.
