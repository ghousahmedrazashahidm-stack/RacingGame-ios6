# Racing Game (iOS 6, iPad, armv7)

Top-down racing game: gas/brake, 5 gears, left/right steering, car type and colour change.

## Build on GitHub
1. Create a new GitHub repo and upload everything in this folder (keep the `.github` folder).
2. Open the **Actions** tab, wait for "Build RacingGame" to finish (or click *Run workflow*).
3. Open the finished run and download the **RacingGame-build** artifact: it holds the `.deb` and `.ipa`.

## Install (jailbroken iOS 6 iPad)
- `.deb`: copy to the device and install with dpkg/iFile/Cydia (installs to /Applications), then respring.
- `.ipa`: unsigned. Install with a tool that fakesigns/AppSync (needs a jailbreak with AppSync).

## Controls
- Left/right arrows: steer. GAS / BRAKE: speed.
- GEAR up/down: each gear has a top speed; shift up to go faster, down for engine braking.
- COLOR / CAR: change paint colour and car (Sedan, Sports, Truck).
