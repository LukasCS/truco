Truco chileno - Chilean card game for two players in one Flutter code base, with online play between browsers and no server | Flutter, Dart, WebRTC, GitHub Actions

- Built a pure-Dart rules engine for Chilean Truco (truco, envido, flor, ties, three-4s options) covered by 44 automated tests, with 0 rule errors across 3,000 simulated matches and 345,221 moves.
- Wrote a computer player that decides only from its own seat's view and won 991 of 1,000 matches against random legal moves.
- Added online play between two browsers over a WebRTC data channel, connected by copy-and-paste codes instead of a signaling server, with the host keeping the only copy of the game.

Skills proved: Flutter, Dart, cross-platform app structure (web, Android, iOS targets), game rules engines, WebRTC peer-to-peer networking, widget and unit testing, static web deployment.
