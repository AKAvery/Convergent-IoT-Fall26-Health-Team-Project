# Notifications: when the phone buzzes

**Problem:** the app hears dozens of sounds a day. A push for each would be blasted at the wearer
and they would switch notifications off, including for the one siren that mattered.

**Rule of thumb:** push only what you would want to be interrupted for, once, and only when you
can't already see the Live screen.

## What gets a push

| Sound | Push? | Style |
|---|---|---|
| Siren, alarm, glass breaking, car horn (the `urgent` labels in `categories.json`) | yes | time-sensitive |
| Someone says your name | yes (no transcript on the lock screen) | time-sensitive |
| Baby crying | yes | normal |
| Dog, cat, knock, clap, appliance, footsteps, speech | never | Live screen only |

Muted sounds (Settings > Filter sounds) never push. Settings > Notifications turns it all off.

## What stops it being spammy (`NotificationPolicy`, Detection target)

1. **Foreground:** nothing is pushed while the app is open; the Live screen already shows it.
2. **Confidence:** at least 0.6.
3. **Sustained:** the sound must have lasted 0.5 s, so one stray detector hit doesn't buzz. Glass
   breaking and car horns are over too fast for that, so they push on the first confident hit.
4. **Once per sound, then a cool-down per kind:** 60 s (siren, alarm, glass, horn), 180 s (baby),
   20 s (name). A 2-minute siren is one notification.
5. **Rate cap for the non-urgent ones:** baby cries at most 4 per 10 minutes. Urgent sounds and
   names are never capped, so a safety sound can't be swallowed by a restless baby.
6. **One banner per kind:** the request id is the kind, so a re-fire replaces the banner.

The numbers are `NotificationPolicy.Tuning`; change them there, no other code depends on them.

## Not done / needs doing in Xcode

- Add the **Time Sensitive Notifications** capability to the app target, or iOS shows those pushes
  as normal ones. Do not use critical alerts (needs an Apple entitlement request).
- The app only hears sounds while it is running; the `bluetooth-central` background mode keeps it
  alive, but iOS can still end it. These are local notifications; there is no server push.
- Not compiled or run: no Swift toolchain on the authoring machine. Run
  `swift test --filter NotificationPolicyTests` in `ios/Packages/SoundRingKit` on a Mac.
- Ideas if it still feels like too much: a quiet-hours window, per-sound toggles for "notify me"
  separate from "show me", a daily digest for baby cries.
