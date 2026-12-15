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
- The 20 minutes count only while you use your Mac. After a minute with no mouse or keyboard input the timer stops (the menu bar shows 💤), unless a video is playing. Five minutes away counts as a break, so the next interval starts fresh.

## Apple Watch nudge

Your Watch shows iPhone alerts, not Mac alerts. To feel a tap when the walk ends, choose **Nudge my Apple Watch when a walk ends** in the menu bar and allow Reminders access.

When a walk starts, PawBreak adds one reminder with an alarm at the walk's end time. iCloud syncs it to your iPhone during the walk, and the iPhone passes the alert to your Watch. This works even if the Mac goes to sleep. If you end the walk early, PawBreak deletes the reminder. It deletes the last finished one when your next walk starts.

PawBreak uses your default Reminders list. If that list does not reach your iPhone (for example, a work account), name a list that does:

```sh
defaults write io.github.aliir74.PawBreak NudgeList -string "Personal"
```

PawBreak is signed locally, so macOS may ask for Reminders access again after a rebuild.

### Buzz only for PawBreak

iOS sets sound and Watch haptics per app, so a Reminders nudge buzzes only if all your reminders do. To keep Reminders quiet, send the nudge through a push app such as [Bark](https://github.com/Finb/Bark) or [ntfy](https://ntfy.sh) and turn on sound and Watch mirroring for that app alone. Quit PawBreak, set a push URL with `{title}` and `{body}` placeholders, then reopen it and turn on the nudge:

```sh
# Bark (timeSensitive lets it through a Focus that allows time-sensitive alerts)
defaults write io.github.aliir74.PawBreak PushURL -string "https://api.day.app/<key>/{title}/{body}?level=timeSensitive"
# ntfy
defaults write io.github.aliir74.PawBreak PushURL -string "https://ntfy.sh/<topic>/publish?title={title}&message={body}"
```

For the Watch to buzz, set up the push app on the iPhone:

1. In **Settings › Notifications › <app>**, turn on **Lock Screen**, **Banners** and **Sounds**. An app limited to Notification Center never reaches the Watch, and it is missing from the Watch app's mirror list.
2. In the **Watch** app, open **Notifications**, scroll to **Mirror iPhone alerts from**, and turn the app on.
3. If you use a Focus such as Work, add the app to that Focus's allowed apps, or the alert waits silently in Notification Center.

With a push URL set, PawBreak skips Reminders. It sends the push when the timer reaches zero and keeps the Mac from idle sleep during the walk so it is awake to send. Closing the lid stops it. An early stop sends nothing.

## Privacy

PawBreak uses a timer and the system idle time. It makes no network calls unless you set a push URL, and it has no analytics, camera access, or step tracking. Your progress stays on this Mac. The optional Watch nudge writes one reminder at a time to Apple Reminders, which iCloud syncs to your devices. If you set a push URL, PawBreak calls only that URL, once at the end of each walk.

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
