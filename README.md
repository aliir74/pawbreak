# PawBreak 🐾

[![GitHub Sponsors](https://img.shields.io/badge/sponsor-30363D?style=for-the-badge&logo=GitHub-Sponsors&logoColor=#EA4AAA)](https://github.com/sponsors/aliir74)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://www.buymeacoffee.com/aliir74)

Every 20 minutes, two pixel cats take over your Mac and ask you to go for a five-minute walk. Pet Hermes or Misha for a joke, then start the timer and leave them to explore.

![Hermes and Misha at the start of Moonlit Pines](docs/pawbreak.png)

## Install

On macOS 13 or later with the Xcode Command Line Tools installed, run the following in Terminal.

```sh
git clone https://github.com/aliir74/pawbreak.git
cd pawbreak
make install
```

This builds and signs the app locally, copies it to `~/Applications`, and opens it. Look for the walking figure in the menu bar. Choose **Take a walk now** for a first look. To start it automatically, add PawBreak to Login Items in System Settings.

## On the trail

- The prompt covers all displays. Start a walk or click **I can’t walk right now** and confirm to dismiss it. You can end a walk early at any time.
- The cats collect a gem each minute. Finish the timer to save all five gems and move to the next of six trails. After the celebration, the next 20-minute interval starts automatically.
- Pause reminders from the menu bar before a presentation. Resuming starts a fresh interval.

PawBreak uses a timer. It has no network calls, analytics, camera access, or step tracking. Your progress stays on this Mac.

To personalize the greeting, quit PawBreak, replace Sam with your name, then reopen the app.

```sh
defaults write io.github.aliir74.PawBreak Nickname -string "Sam"
```

## Development

`make build` creates `.build/PawBreak.app` from Swift and AppKit sources. The icon and scenes are drawn in code.

`make test` runs a short full-screen demo on the built-in Mac display. It checks the buttons, accelerated timer, rewards, trail changes, early exit, and pause. Test screenshots go to `.build/tests`. The test uses separate in-memory progress.

## Support This Project

- Star this repo
- Report bugs and submit PRs
- [Sponsor on GitHub](https://github.com/sponsors/aliir74) or [Buy me a coffee](https://www.buymeacoffee.com/aliir74)
