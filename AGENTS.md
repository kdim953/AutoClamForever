# AutoClam Forever: agent notes

- Repo: https://github.com/kdim953/AutoClamForever (the installed folder is the git checkout).
  Master copy for other machines is also `\\10.0.2.11\strken\wow\custom-addons\AutoClamForever`
  (publish with `Sync.bat -Publish -Only AutoClamForever`).
- Written from scratch. Open Sesame / GogoLoot (MIT) were read for ideas only; the owner asked
  that their code not be copied. Keep it that way.
- `## Interface: 16001` only: Data.lua is Forever's item list. Another flavor needs its own data.
- Data.lua is generated, not hand-edited: Forever ItemSparse CSV from wago.tools, Flags_0 & 0x4,
  InventoryType 0, minus `\btest\b|QATest|[DNT]|[PH]|[NYI]|(TEMP)|deprecated|^Level N `, minus
  IDs 200000-239999 (Season of Discovery), minus 11422/11423; plus 285366 by hand.
  DEFAULT_IGNORE reasons come from GogoLoot's Camelot data. LOCKED = LockID ~= 0.
- Saved list changes are sparse (`db.actions` only stores departures from the default; REMOVED
  marks a shipped item taken off), so data updates reach untouched items.
- Opener keeps no queue: each step rescans bags. Busy holds (cast, vendor, loot window, cursor,
  popup, item tooltip) poll at 1s only while something waits; other holds wait for events.
- EUI theme uses only the public `EllesmereUI.RegisterSkin` API; EUI skins can't be undone, so
  theme switches prompt a reload.
- No Lua interpreter on this machine; `scratchpad/lualex.pl`-style bracket/block checks plus
  in-game `/reload` testing are the verification path.
- Releases: CurseForge project 1855175. `.github/workflows/release.yml` runs the BigWigs packager
  (Interface 16xxx = Forever) on any pushed tag; uploading needs the `CF_API_KEY` repo secret,
  which the owner manages (never handle the token). Manual "Run workflow" = dry run, zip as an
  artifact. CurseForge's own automatic packaging stays OFF to avoid double uploads.
- Wago Addons (addons.wago.io/addons/autoclamforever) pulls releases from GitHub Releases via its
  own webhook (target Forever; zip must end in -forever.zip). No Wago token in the workflow, so
  never add X-Wago-ID/WAGO_API_TOKEN too, or releases upload twice.
- README.md IS the store description (Wago imports it from GitHub; CurseForge gets it pasted).
  Keep it in step with features. Credit links stay platform-neutral (GitHub), except the original
  AutoClam, which only exists on CurseForge.
- Received lockboxes: a lockbox (ns.LOCKED or user-added) first seen *still locked* while Mail/Trade/
  GuildBank is open (or within 5s of MAIL_CLOSED/TRADE_CLOSED/GUILDBANKFRAME_CLOSED) is someone
  else's: its item GUID goes in db.receivedLockboxes (pruned after 60 days unseen) and it is never
  auto-opened while db.sealReceivedLockboxes is on. Arriving already unlocked = owner's box back.
