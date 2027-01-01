# weelee-ios

Weelee for iPhone, written in SwiftUI. It matches the Expo app in
[weelee-native](https://github.com/priclist/weelee-native) screen for screen and talks to the same server,
[weeleeapi](https://github.com/priclist/weeleeapi).

## Run it

1. Start weeleeapi on this Mac (see its README). It listens on port 3002.
2. Open `Weelee.xcodeproj` in Xcode, pick an iPhone simulator and press Run.

Debug builds talk to `http://localhost:3002`. Release and App Store builds use the `WEELEE_API_URL`
build setting of the Weelee target: change it from `https://api.example.com` to the server's real
address (the `DOMAIN` in weeleeapi's `.env` on the server) before archiving.

To sign in without email set up, start weeleeapi with `DEMO_LOGIN=1`: Debug builds then show the
code on screen. Release builds never do.

## Test it

Press Cmd+U in Xcode. The tests in `WeeleeTests` check the same money, filter, opening-hours and
viewing-slot rules as the Expo app's `logic.test.ts`, that server replies decode, the sell form's
checks, favourites and searches kept on the phone, and that colours are safe to resolve off the main
thread.

## Notes

- Everything runs on the main actor by default (Swift 6, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`).
  Anything SwiftUI or UIKit may call from its render thread, such as a dynamic colour, a
  `keyframeAnimator` or a `Shape`, must be `nonisolated`, or the app traps on iOS 27.
- `tools/sim-mirror.py` shows the running simulator in a browser, view only.
- Not included yet: push notifications (weeleeapi only sends web push today) and Apple or Google
  sign-in.
