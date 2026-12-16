# Truco chileno

The Chilean card game Truco for two players, written once in Flutter for the browser, Android and iPhone.
Play against the computer, pass one device between two people, or play online between two browsers with
no game server: the two browsers connect directly over WebRTC after the players swap two codes by copy and paste.

Page (after the laptop publishes it): https://lukascs.github.io/truco/

## Why this project

Job postings ask for cross-platform mobile work in React Native or Flutter. This repository shows one Flutter code
base with a pure-Dart rules engine under 44 automated tests, a computer player, three ways to play, peer-to-peer
networking without a server, screen tests, and a release web build that GitHub Pages can serve as static files.

## Run it

```
python tools/see_it_run.py          # analyze, test, simulate, build for the web, serve site/ and check it (exit 0 = works)
flutter run -d chrome               # play in a browser during development
python tools/see_it_run.py --update-site   # also copy the new web build into site/
```

`site/` holds the release web build that GitHub Pages serves (`flutter build web --release --no-web-resources-cdn
--base-href /truco/`). It is plain files: no server code. The CanvasKit files are bundled so the page does not load
them from a Google CDN.

## The three ways to play

| Mode | How it works |
|---|---|
| Against the computer | You are player 1. The computer decides only from what its own seat can see (`lib/engine/bot.dart`): it sings envido with 27 points or more, calls truco with strong cards, bluffs about 8 % of the time on answers, and plays the cheapest card that wins the trick. |
| Two players on one device | After each move that passes the turn, the screen covers the cards until the next player taps "Soy Jugador N". |
| Online, browser to browser | The host taps "Crear partida" and sends the invitation code (or a link `https://lukascs.github.io/truco/#join=...`). The guest pastes it and sends back an answer code; the host pastes that and the game starts. |

### How online play works without a server

- `lib/net/webrtc_link.dart` opens a WebRTC data channel (package `flutter_webrtc`, which works on the web, Android and iOS).
- The offer and the answer, with all network candidates, are gzip-compressed and written as `TRUCO1:` plus URL-safe
  base64 (`lib/engine/signal_code.dart`), so they fit in a chat message or a link.
- The host keeps the only copy of the game (`HostSession` in `lib/engine/session.dart`) and sends the guest only the
  guest's view; the guest sends back its moves. The guest never receives the host's cards during a hand, and an
  illegal move from the guest is refused. Both are covered by tests that play whole matches over an in-memory link.
- A public STUN server (`stun.l.google.com:19302`, run by Google) is used only to learn each device's public address;
  it never carries the game. Players on the same network do not need it. There is no TURN relay, so two players behind
  very strict networks may not connect; adding a TURN relay would cost money or need a server, so it is left out.

## Rules played (Chilean Truco)

In southern Chile (Patagonia, Chiloé and nearby areas) Truco is played with the Argentine rules, and the flor is
usually played. Sources:

- Spanish Wikipedia, "Truco (juego de naipes)", paragraph on Chile and the "flor negra" rule:
  https://es.wikipedia.org/wiki/Truco_(juego_de_naipes) . An older copy of the same article (es-academic.com) also
  describes the "cambio de mano" rule for three 4s in Chilean Patagonia: https://es-academic.com/dic.nsf/eswiki/1172311
- John McLeod, "Argentinean Truco", pagat.com: https://pagat.com/put/truco_ar.html (card ranking, envido and truco
  values, ties).

What the engine does (`lib/engine/game.dart`):

1. **Deck**: 40 Spanish cards, no 8s or 9s. Three cards each.
2. **Card order**, high to low: ace of espada, ace of basto, 7 of espada, 7 of oro, all 3s, all 2s, ace of oro and ace
   of copa, 12s, 11s, 10s, 7 of copa and 7 of basto, 6s, 5s, 4s.
3. **Tricks**: two of three tricks win the hand. After a tie ("parda") the same player leads again; the hand goes to
   the winner of the earliest trick that was not a tie; three ties go to the mano (the player who leads first).
4. **Truco**: the hand is worth 1. Truco makes it 2, retruco 3, vale cuatro 4. Only the player who accepted the last
   call may raise next; a raise while answering accepts the call. Refused: the caller scores 1, 2 or 3.
5. **Envido**: two cards of one suit score 20 plus their values (face cards count 0), otherwise the highest card.
   Envido 2, real envido 3, falta envido = the points the leader still needs. At most envido, envido, real envido,
   then falta envido. Refused: 1 point for a first call, otherwise the total accepted before the last call. Tie: the
   mano wins. Envido is sung only in the first trick by a player who has not played a card, and not after a truco was
   accepted; the first truco may be answered with envido ("el envido va primero").
6. **Flor** (on by default): three cards of one suit score 3 and there is no envido that hand. Two flores: the higher
   flor (20 plus the three values) scores 6.
7. **Three 4s** (option): "cambio de mano" (ask for a new deal, the default), "flor negra" (counts as a flor worth 3 that
   loses to any real flor), or no rule.
8. **Irse al mazo**: the player gives up the hand and the rival scores what the hand is worth at that moment.
9. **Match**: first to 30 points (15 for a short match).

Left out on purpose: contraflor and contraflor al resto, teams of four or six players, and the extra envido point
some tables give when the mano folds before the envido.

## Measured numbers

All from runs on 2026-12-16 in the build workspace (Linux).

| What | Result | Command |
|---|---|---|
| Automated tests | 44 pass (33 rules, 6 simulation and online, 5 screen) | `flutter test` |
| Heuristic computer player against random legal moves | won 991 of 1,000 matches (99.1 %) | `python tools/prove.py` |
| Heuristic player against itself | 526 to 474 over 1,000 matches | `python tools/prove.py` |
| Rule bookkeeping errors in 3,000 matches (50,039 hands, 345,221 moves) | 0 | `python tools/prove.py` |
| Time for those 3,000 matches | 3.65 s | `python tools/prove.py` |
| One-command check | 16 of 16 checks pass | `python tools/see_it_run.py` |
| Web build | 42 MB in `site/` (a browser loads one CanvasKit variant of about 7 MB plus 2.7 MB of app code) | `du -sh site` |

## Tested versions

- Flutter 3.50.3 (stable), Dart 3.14.3, flutter_webrtc 1.8.0, archive 4.7.1
- Python 3.13.18 (tools), Node 22.23.5 (only for `node --check` on the built JavaScript)
- Linux x86-64

## Not run yet

- **A real WebRTC connection between two browsers.** The build workspace may not launch a browser, so the copy-paste
  connection itself was never tried. The code format, the host/guest protocol and the hidden-card rule are tested
  over an in-memory link; the laptop session should open the page in two browsers and play one hand.
- **The page in a real browser.** The web build was compiled, checked with `node --check` and served by a static
  server, but no browser opened it here. The screenshots in `shots/` were rendered by Flutter's own test renderer from
  the real app widgets and real fonts at 1280x800 (`flutter test test_screens/screenshots_test.dart`), not taken in a
  browser.
- **Android APK.** The Android SDK download (dl.google.com) is blocked in the build workspace. On a machine with the
  Android SDK: `flutter build apk --release`.
- **iPhone build.** Needs a Mac with Xcode and a paid Apple developer account, so it is not built.
- **CI and GitHub Pages.** `.github/workflows/ci.yml` (actions pinned by commit SHA) was written but has not run on GitHub.

## Project layout

```
lib/engine/   rules engine, views, computer players, online session, connection codes (pure Dart, no Flutter)
lib/ui/       home, table, online setup and rules screens; card art drawn with code
lib/net/      WebRTC data channel link
test/         rules, simulation, online protocol and screen tests
test_screens/ screenshot renderer
tool/         match simulator used by tools/prove.py
tools/        see_it_run.py, prove.py
site/         release web build for GitHub Pages
shots/        screenshots, 1280x800
```

## Credits

Card faces, backs and suit symbols are drawn with code in `lib/ui/card_widget.dart`. Font: Roboto (Apache License
2.0, `fonts/LICENSE-Roboto.txt`).
