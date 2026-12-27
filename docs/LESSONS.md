# Kestrel OS lessons

Mistakes already made on Kestrel OS and how they were fixed. Collected on 2026-12-26 from
the repo's failed GitHub Actions runs, the fix commits after them, and bug reports from
Nicholas's iPad. The live list is `docs/LESSONS.md` in the repo; this file is the starting copy.

Each entry: **what you see** → why it happened → fix → how to avoid it next time.

## Swift compile errors (CI is the only compiler; there is none in the cloud session)

1. **`switch must be exhaustive` in zContainer files (HomeScreenModel*.swift)** → a new case
   (`HomeItem.kestrel`) was added to an enum that zContainer switches over in 4+ files.
   Fix: add the case to every switch. Avoid: before adding an enum case, `grep -rn "case .widget"`
   (or another existing case) across the repo and update every switch in the same commit.
   (run #23, fix 8862ea8)
2. **`main actor-isolated static property 'folder' can not be referenced from a nonisolated context`**
   → a `static var` on a SwiftUI View type is MainActor-isolated and was read from a background
   context. Fix: mark helpers like this `nonisolated static`. Avoid: static helpers on Views that
   touch only files or constants should be `nonisolated` from the start. (run #23)
3. **`function declares an opaque return type, but has no return statements`** → a computed
   `some View` property used `if/switch` without `@ViewBuilder`. Fix: add `@ViewBuilder`.
   Avoid: every `some View` property or function with branches gets `@ViewBuilder`. (run #23)
4. **`value of optional type 'String?' must be unwrapped`** on LiveContainer/zContainer ObjC
   APIs (e.g. `appInfo.displayName()`) → ObjC methods without nullability notes come back
   optional. Fix: `?? "App"`. Avoid: treat every ObjC getter from LC/zC as optional. (run #27, b57212c)
5. **`instance method 'id' requires that X conform to 'Hashable'`** → `.id(value)` or
   `ForEach` with a struct that was only `Equatable`. Fix: make it `Hashable`. (run #27)
6. **`extra arguments ... missing argument for parameter 'stanza'`** → called a memberwise
   init that doesn't exist because the type has a custom failable init (`PerchPackage(stanza:...)`).
   Avoid: open the type and read its real initializers before constructing it. (run #27)
7. **`type 'Dimension' has no member 'centimeters'`** → array literal `[UnitLength.meters, .centimeters]`
   returned as `[Dimension]` infers the base type. Fix: `let u: [UnitLength] = [...]; return u`.
   Avoid: give unit arrays an explicit concrete type. (run #38, 71e5cd5)
8. **Kestrel views need iOS 26 APIs but the targets are 17.5** → mark Kestrel types
   `@available(iOS 26, *)` and keep zContainer's deployment target (17.5). Raising the target
   to 26 caused launch crash risk (3568453).
9. **Name clashes with zContainer** → zContainer has many `Home*` types. Prefix new Kestrel types with `K`.

## Objective-C and linker errors

10. **`cannot jump from switch statement to this case label`** (LCHomeButtonViewController.m) →
    a variable declared inside a `case` without braces. Fix: wrap each case body in `{ }`. (run #33, fd19650)
11. **TweakLoader: `linker command failed`** → TweakLoader (injected into guest apps) called
    `[LCSharedUtils ...]`, a class it doesn't link. Fix: `[(id)NSClassFromString(@"LCSharedUtils") ...]`.
    Avoid: code under `TweakLoader/` may only use classes it links; look others up at runtime. (run #34, abb6e29)
12. **The CI log hides the undefined symbol names** → build.yml greps the log for `error:` only.
    When you see a bare `linker command failed`, read `Undefined symbols` / `referenced from`
    context with `scripts/ci_errors.sh`, or widen the grep in build.yml to include
    `Undefined symbol|referenced from|ld: `.
13. **`framework 'UIUtilities' not found` / undefined symbols in LiveContainerShared** → a source
    file (ZCJITSpawner.m) was missing from the target. Check target membership in the pbxproj
    when moving code between LiveContainer and zContainer. (run #8)
14. **SideStoreSupport headers fail `VerifyModule` (`expected ')'`)** → Xcode's module verifier
    trips on zContainer headers. Fix: `ENABLE_MODULE_VERIFIER=NO` in the build. (run #7, 59f699b)

## Repo and workflow

15. **`'LiveContainer.xcodeproj' does not exist`** → the old `.gitignore` ignored `*.xcodeproj/`.
    Check `git status --ignored` after bringing in upstream code. (run #4, d5a84dd)
16. **`SourceBox.ipa couldn't be opened`** → `*.ipa` in `.gitignore` dropped bundled resources
    (SourceBox.ipa, SideBackup.ipa). Add `!` exceptions for them. (run #9, 153b3b4)
17. **A push to `main` builds and publishes a Release.** Work on a branch (e.g. `kestrel-4`), get a
    green run there, then move `main`. Docs-only commits on `main` still make a release.
18. **Artifacts can't be downloaded from the cloud session** (blob storage blocked). The user
    downloads the plain `.ipa` from the repo's Releases page instead.

## On the iPad (GUI and runtime): Nicholas's reports

19. **"App bundle not found, make sure the .app is in a Payload folder"** → he picked the zipped
    artifact, not the .ipa. Releases now carry the plain `.ipa`; the workflow checks
    `unzip -l` shows `Payload/<App>.app/Info.plist`.
20. **Crash at open when run inside zContainer** → Kestrel OS is itself a container; running it as a
    guest of another container can't work. Install it directly with SideStore. A launch guard
    falls back to the plain container UI after 2 quick crashes.
21. **Taps stopped working everywhere** → a window-wide `.simultaneousGesture(TapGesture())` on the
    overlay ate taps meant for zContainer's home below it. Avoid gestures on full-screen layers;
    a full-screen overlay should pass touches through (`allowsHitTesting(false)` where empty).
22. **Exit button vanished and couldn't come back** → it was hidden entirely. Dim it (opacity 0.3)
    and keep a way back (three-finger tap).
23. **"LiveProcess extension missing" with one App ID** → free accounts give few App IDs; the
    1-App-ID build has no PlugIns. Code must fall back to classic mode when an extension is absent.
24. **No sound in Silent Mode** → ambient audio category. Map Ambient/SoloAmbient to Playback
    (with a Settings switch).
25. **Nothing has been tested on a device by Claude.** Every "fixed" claim about touches,
    gestures, JIT, camera or audio stays "not verified on device" until Nicholas confirms.

26. **Every build fails at once with no steps run; the annotation says "The job was not started
    because recent account payments have failed or your spending limit needs to be increased"**
    → the GitHub account ran out of Actions minutes for private repos (macOS runners use them
    fast). Nothing in the code is wrong, and pushing again changes nothing. Logs say "BlobNotFound"
    because no job ran. Read the reason with
    `gh api repos/nmorcka-cell/kestrel-os/check-runs/<job id>/annotations`. Fix: only the owner can,
    in GitHub Settings > Billing and plans (payment method or spending limit), or by waiting for the
    monthly free minutes. Avoid: check the newest run's annotations before assuming a code error,
    and say plainly that unbuilt versions were never released. (runs #62 to #65, Dec 26 2026)

27. **An install or Zeus link left for the Home Screen is ignored after Kestrel relaunches** →
    the code only looked for it in `onChange(of: scenePhase)`, which doesn't fire for the
    window's first `.active`. Fix: also check in `.task`/`onAppear`. Avoid: anything that must
    run "when Kestrel comes back" must also run on a cold launch. (branch kestrel-bugfix, unbuilt)

28. **Build fails with no steps; annotation "The job was not acquired by Runner of type hosted
    even after multiple attempts"** → GitHub had no free macOS arm64 machine (capacity), not a
    code or billing problem. Fix: start it again (`gh api -X POST .../actions/workflows/build.yml/dispatches -f ref=<branch>`);
    the second try ran. Avoid: read the annotation before touching code; a branch not in
    build.yml's push list (e.g. kestrel-bugfix) only builds by dispatch. (Dec 27 2026, runs 52060752492, 52063304038)

29. **A bundled engine (SideStore) brings its host's habits with it** → packing it as is would have
    offered zContainer's own .ipa as Kestrel's "update", relaunched Kestrel in a loop, written
    sign-in details to a log, handed the UDID to apps and loaded tweaks into the process that holds
    the Apple Account. Fix: hooks in SideStoreSupport/SideStoreHooks.m and checks in LCBootstrap.m;
    see "The signer (5.1)" in HANDOVER. Avoid: before packing any third-party binary, list its
    URLs, logs, Keychain use, app groups and launch behavior, pin its sha256 in build.yml, and
    compare it with the upstream build (Scripts/signer_provenance.py). (Dec 27 2026)

30. **"It's in the repo" isn't "it's in the app"** → the SideStore engine sat in
    Resources/Frameworks since 4.0, but build.yml never copied it, so its icon led nowhere. Fix:
    copy it, and check for it in the Layout step. Avoid: for every bundled part, add a layout check.
    Built-in JIT has the same shape: it needs an extension the 1 App ID version leaves out.
    (Dec 27 2026)

31. **A bundled signer that "refreshes" its host app can lie about it** → 5.1's SideStore engine
    took its host for `app.reiko.zcontainer`, so refreshing Kestrel OS would have renewed an app ID
    nobody uses and shown 7 new days. Found by reading the refresh path after the release. Fix: hide
    the host from its lists (KSEngineID). Avoid: for each action a bundled engine offers, trace which
    bundle ID and app groups it sends, before the release and not after. (Dec 27 2026)

32. **No free Apple silicon Mac for an hour or more** → the arm64 runners were full, so builds waited
    or ended with "not acquired". Fix: check that code compiles on `macos-15-intel`, which starts much
    sooner, on a throwaway branch that is never merged. Its Xcode is older (26.3) and stops on code that
    `macos-26` accepts, and its simulator needs StikJIT left out (it has no simulator version),
    `ENABLE_MODULE_VERIFIER=NO` and `xcconfigs/Simulator.xcconfig`. Avoid: releasing from it. Only
    `macos-26` makes releases. (Dec 27 2026, runs 52145175902, 52146551223)

33. **Ending Kestrel's process on purpose looks like a crash** → the Troubleshooter keeps a record of
    each run and reports the ones that ended without saying goodbye. Fix: call `KSRunLeaving()`
    before any `exit`, `abort` or `kill` that is meant. Avoid: adding a new way to restart or close
    the process without it. (Dec 27 2026)

34. **Node crashes on iSH's emulator in hot loops, and with `--jitless` still sometimes as it ends** →
    it writes machine code as it goes, which the emulator can't always follow. Fix: `NODE_OPTIONS=--jitless`
    in Linux/, QuickJS for running JavaScript, and say so in the app. Avoid: test a language with a loop that runs
    long enough to be compiled, not with `6*7`. (Dec 27 2026)

35. **A test build waited over an hour for a free Mac, with an old commit** → GitHub ran out of macOS arm64
    machines while several branches were building. Fix: the checkout step takes the test branch's newest code
    when the build's turn comes, so push with `[skip ci]` and keep one run queued. Avoid: starting a new run for
    each push. tree-sitter-swift (`pip install tree-sitter tree-sitter-swift`) finds syntax errors here at once.
    (Dec 27 2026)

36. **SwiftTerm's `Color` clashes with SwiftUI's** → import it in one file only and give that view closures.
    (Dec 27 2026)
