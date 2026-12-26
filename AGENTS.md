# AGENTS.md

Guidance for anyone (human or AI agent) changing this repo.

## What this is

Groan Tubes is a PWA that turns a phone into a groan tube: tilting it slides a virtual
weight along the phone's long axis, and a physical model synthesizes the groan in real
time. It's Vite + TypeScript with no framework, deployed to GitHub Pages.

| Path | What's there |
| --- | --- |
| `src/main.ts` | UI, motion permission and sensor handling, main loop, audio lifecycle |
| `src/physics.ts` | The sliding weight (stiction, terminal speed, end-cap impacts) |
| `src/audio.ts` | Presets and the voice that drives the model from the weight |
| `src/groan-processor.js` | AudioWorklet: reed wavetable into a waveguide tube |
| `src/seasonal.ts` | Seasonal easter-egg sounds (Ghost, Santa) and the `groanTubes` console API |
| `src/celebrate.ts` | Milestone celebrations (confetti canvas, banner) |
| `src/stats.ts`, `src/stats-view.ts` | Lifetime stats (localStorage) and the stats strip and sheet |
| `src/style.css` | Layout and the per-sound tube skins (`body[data-skin=…]`) |
| `public/` | Manifest, service worker (`sw.js`), icons, `.nojekyll` |
| `vite.config.ts` | Relative base, and the build step that writes the file list into `sw.js` |
| `.github/workflows/` | Production deploy, PR previews, commit checks |
| `garmin/` | Garmin Connect IQ watch app (Monkey C): the forearm is the tube. See its README |

## Commands

```sh
pnpm install
pnpm dev     # http://localhost:5173
pnpm build   # typecheck (tsc --noEmit) + build to dist/; run before every push
```

Motion sensors need HTTPS or `localhost`. Use a PR preview to test on a phone.

## Workflow: branches, PRs and previews

1. **Never push to `main`.** Branch from it as `<type>/<short-kebab-description>`, using
   a Conventional Commit type, e.g. `feat/cow-skin` or `fix/ios-motion-prompt`.
2. Commit with Conventional Commits (below).
3. Open a PR into `main` with a Conventional Commit title.
4. **Preview:** `preview.yml` builds the branch and publishes it to
   `https://abbondanzo.github.io/groan-tubes/pr-preview/pr-<number>/`, then posts the
   link as a PR comment. It updates on every push and is deleted when the PR closes.
   Fork PRs get no preview. The app opens from its offline cache, so after a push the
   first reload of a preview you've already opened still shows the old build while it
   downloads the new one. Reload again to see it.
5. **Merge with "Squash and merge".** The PR title becomes the commit on `main`.
6. **Production:** `deploy.yml` builds `main` and publishes it to the root of the
   `gh-pages` branch, which GitHub Pages serves from
   `https://abbondanzo.github.io/groan-tubes/`.

The `gh-pages` branch is generated. Don't edit it by hand. Production deploys must keep
`clean-exclude: pr-preview` and `force: false`, or they will wipe live previews.

## Conventional Commits

Format: `<type>(<optional scope>): <summary>`, plus an optional body and trailers.

- **Types:** `feat`, `fix`, `perf`, `refactor`, `style`, `docs`, `test`, `build`, `ci`,
  `chore`, `revert`.
- **Scopes (optional):** `audio`, `physics`, `ui`, `pwa`, `garmin`, `ci`, `deps`, `docs`.
- **Summary:** imperative mood, lower case, no trailing period, about 72 characters max.
- **Body:** explain *why*, wrapped at 100 characters max.
- **Breaking changes:** `feat!: …` or a `BREAKING CHANGE:` trailer.

Examples:

```
feat(audio): add a moo preset
fix(pwa): stop audio when the page is hidden
ci: deploy PR previews to gh-pages
docs: document the release workflow
```

`conventional-commits.yml` checks every PR title and every commit on the branch, using
`commitlint.config.mjs`. Keep the scope list in that file and the PR-title check in step
with each other.

## Easter eggs

Seasonal sounds appear as extra sound buttons, by the phone's local date:

| Sound | In season | What it does |
| --- | --- | --- |
| 👻 Ghost | Oct 31 | High, wavering "wooo" (vibrato), ghost-in-a-glass-tube skin |
| 🎅 Santa | Dec 24–25 | Each flip is three "ho"s (`pulses`), lands with sleigh bells (`impact: "jingle"`), Santa-suit skin |

Unlock them any day from the browser console. Unlocks are saved per device in
localStorage, and locked sounds still appear in season:

```js
groanTubes.help()
groanTubes.unlock("ghost")  // "santa" | "all"
groanTubes.lock("all")
groanTubes.list()
```

**Milestones:** reaching 100, 1,000 and 10,000 groans (`MILESTONES` in `src/stats.ts`)
sets off a celebration once, as the groan that hits it ends. Each tier is bigger:
confetti, a banner, a fanfare (`GroanVoice.fanfare`) and vibration. Under
`prefers-reduced-motion` only the banner shows. The stats sheet shows the badges.
Preview any tier with `groanTubes.celebrate(100 | 1000 | 10000)`.

To add a seasonal sound, add an entry to `SEASONAL` in `src/seasonal.ts` (dates, emoji, preset
values), a `body[data-skin="<id>"]` skin and a `.bar-<id>` colour in `src/style.css`.
Render it offline to check its level against Groan (RMS around 0.07–0.1).

## Things that are easy to break

- **iOS motion permission.** `DeviceOrientationEvent.requestPermission()` must be called
  synchronously in the tap handler, before any `await`, or iOS rejects it without showing
  the prompt.
- **iOS audio unlock.** Create the `AudioContext` and call `resume()` inside that same
  tap.
- **Audio when hidden or locked.** On `visibilitychange` (hidden), `pagehide` and
  `freeze`, the app fully tears audio down: gain to 0, disconnect, close the context.
  Suspending only froze the voice at full volume. Coming back requires a tap. iOS
  doesn't reliably send these on lock while audio plays (the `playback` audio session
  makes it a media player), so there are backstops:
  - The worklet mutes itself if the per-frame `heartbeat()` stops for 0.2 s.
  - A frame gap over 1 s tears audio down.
  - Any outside pause (media controls, calls) shows up as a context `statechange`,
    and it tears audio down too.
  - The audio session goes back to `auto` whenever the app isn't playing.
- **Off-rate audio clocks.** Some iPhones play a context slower than its `sampleRate`
  says, which drops the pitch. `measureClock()` compares the audio clock with the wall
  clock and corrects it through the worklet's `rate` param. Keep that in place.
- **Worklet URL.** The worklet is imported with `?url`, so its filename is hashed. Don't
  move it to `public/`: a stale cached worklet would pair with newer main-thread code.
- **Offline and updates.** The build fills in `BUILD` in `dist/sw.js` with every file
  it emitted and a hash of them all (`vite.config.ts`). Installing the worker caches the
  whole build, so one visit is enough to work offline, and every open is served from
  that cache without touching the network. A new deploy installs in the background
  (also checked whenever the app comes back to the foreground) and shows on the next
  open. Never reload a running page when a new worker takes over. The worker keeps the
  previous build's cache because a page still running it loads the audio worklet again
  every time audio starts. A worker change gets a fresh cache on its own, with no
  version to bump. Keep the `const BUILD = …;` line in `public/sw.js` on one line: the
  build replaces it.
- **Service worker scopes.** Production and previews share an origin. Each worker uses
  caches named after its own scope, and the production worker ignores `pr-preview/`.
- **Home-screen icon.** Keep the manifest's icons PNG only. iOS can't use an SVG on the home
  screen, and Safari is reported to prefer an SVG entry over the PNGs, which leaves a plain
  letter tile. `icon.svg` is only the browser-tab favicon. iOS saves the icon when the app is
  added, so to check a change, remove the app and add it again.
- **Relative base.** `base: "./"` in `vite.config.ts` lets the same build work at the
  root and in any preview subfolder. Keep asset and manifest paths relative.
- **The sound is tuned to real recordings.** The reed holds a nearly steady pitch, and
  the groan is the tube's resonances sliding as the air column changes length. The first
  flip shrinks the column and the return flip grows it. To change the sound, render it
  offline (`OfflineAudioContext` + `GroanVoice.create`) and compare spectrograms with a
  real recording rather than tuning by ear.
- **The watch app shares the physics.** `garmin/source/Slider.mc` is a port of
  `src/physics.ts`. Change one, change the other. The watch can only play tones, so its
  groan is planned ahead as a pitch glide (`garmin/README.md`).
- **Thunks need a run-up.** A weight resting against a cap stays put, and an end-cap hit
  only counts after travelling `MIN_RUN` of the tube since it last started or turned
  around, faster than `MIN_IMPACT`. Without that, a resting weight clicked on every slow
  frame.

## Before opening a PR

- `pnpm build` passes.
- On the preview, on an actual phone if the change touches sensors, audio or the PWA:
  tap to start, flip both ways for each sound, background the app mid-groan (it must go
  silent) and come back.
- If the change touches `sw.js` or the build: open the preview once, turn on airplane
  mode, then reopen it. It must load and play.
