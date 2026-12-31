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

This builds and signs the app locally, copies it to your Applications folder, and opens it. An existing copy is updated in place. Look for the walking figure in the menu bar. Choose **Take a walk now** for a first look. To start it automatically, add PawBreak to Login Items in System Settings.

## On the trail

- A small countdown appears 30 seconds before a walk. Click **Walk now** to start early. At zero, PawBreak waits for two seconds without input, up to 30 more seconds, so you can finish typing.
- Click **Snooze 5 min** on the countdown or invitation to get five more minutes of work time. The countdown returns for the last 30 seconds. Snoozing does not count as a skip.
- Click **Skip this turn** on the countdown or invitation to drop this walk. The next one comes after a full 20 minutes of work time. The journal counts it as skipped.
- PawBreak automatically skips the invitation after three minutes without a click. Petting either cat restarts the timer.
- The invitation covers every display. Ending a walk early cancels the nudge. Neither skipping nor ending early awards gems.
- Finish five minutes to earn five gems and advance to the next of six trails. The Watch nudge goes out at the finish. If you’re still away, the celebration waits for input. Open **Trail shop** from the celebration, choose **Back to work**, or let it close after five seconds.
- The work timer pauses after a minute without input outside a meeting or detected video. Five minutes away resets the work timer. **Pause reminders** pauses indefinitely and **Resume reminders** starts a fresh interval.

## Video and meetings

PawBreak hides scheduled reminders during video playback, including Netflix in Ardia. Look for **▶** in the menu bar and **On hold · Video playing** in the menu. This works independently of the meeting setting. PawBreak recognizes WebKit and Chromium video signals that keep the display awake. Audio alone and generic keep-awake requests leave reminders on.

**Hold reminders during meetings** is on by default. PawBreak checks whether the default camera is active. On macOS 14.2 and later it also checks for microphone use by common call apps and browsers, including Zoom, Teams, Slack, FaceTime, Safari, Chrome and Ardia. On older systems it checks the default microphone instead.

Browsers can tell macOS they have an active WebRTC connection. PawBreak holds reminders while that signal is present, even with the mic and camera off.

Recordings and non-call WebRTC connections can also trigger a hold. For meetings without a detectable signal, choose **Meeting for 30 minutes** or **Meeting for 1 hour** in the menu. **End timed meeting** ends the manual hold.

Work time continues during a hold. The warning and any scheduled invitation disappear. If a walk came due, PawBreak waits a minute of work time after all holds end, including a fresh 30-second countdown. **Take a walk now** still lets you start a walk yourself.

## Trail shop and walk journal

Open either from the menu bar. Buy berry bows (10 gems), crowns (20), fireflies (15) or northern lights (30). Buying equips the item. Switch or remove owned items for free. Combine one accessory with one sky effect on all six trails. Existing walks keep their full value, and spending gems never changes your trail.

The **Walk journal** shows the last seven local calendar days. Finished counts include manual walks. Skipped walks, walks ended early and five-minute idle breaks have separate columns. Minutes come from completed timers. **Clear journal** leaves your gems, purchases and trails intact. Earlier versions saved a lifetime total, so dated history starts with this update.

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

PawBreak uses a timer, system idle time and macOS power assertions for video playback. It never reads tab titles or URLs. Meeting detection checks device activity and macOS power assertions for active WebRTC connections. Turn off **Hold reminders during meetings** to stop the meeting checks. PawBreak never captures audio, video, screen content or keystrokes. Your progress and daily counts stay on this Mac. There are no analytics or step tracking. The optional Watch nudge writes one reminder at a time to Apple Reminders, which iCloud syncs to your devices. If you set a push URL, PawBreak calls only that URL, once at the end of each walk.

To personalize the greeting, quit PawBreak, replace Sam with your name, then reopen the app.

```sh
defaults write io.github.aliir74.PawBreak Nickname -string "Sam"
```

## Development

`make build` creates `.build/PawBreak.app` from Swift and AppKit sources. The icon and scenes are drawn in code.

`make test` exercises AppKit views offscreen, with controlled input, meeting state and walk deadlines. It checks the six trails, alert timing, purchases, balance migration, journal rollover and exits. Screenshots go to `.build/tests`. Tests use isolated progress and simulated Watch alerts.

`make check` runs everything CI does: formatting, warnings, the release build, the tests and full coverage. See [CHECKS.md](CHECKS.md).

## Support This Project

- Star this repo
- Report bugs and submit PRs
- [Sponsor on GitHub](https://github.com/sponsors/aliir74) or [Buy me a coffee](https://www.buymeacoffee.com/aliir74)
