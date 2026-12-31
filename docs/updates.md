# Updates over Wi-Fi

You can change the panel or its settings on a computer and send it to the Kindle without a cable. Each time the panel downloads the weather, it asks your computer whether there is something new. If the computer is off, nothing happens.

## Set it up once

1. Give your computer a fixed address in your router.
2. Create the keys: `npm run key`. They are stored in the folder `private`, which git ignores.
   - `update-private.pem` signs the updates. Keep it to yourself and back it up together with `last-build.json`, which appears later and remembers the last build number.
   - `update.pem` lets the Kindle check them.
3. Copy your `config.txt` into `private` and set the address of the computer there:

   ```
   UPDATE_URL=http://192.168.1.20:8377
   ```

4. With the cable, copy `private/config.txt` and `private/update.pem` into the folder `weatherpanel` on the Kindle and start the panel again.

## Send a new version

```sh
npm run send
```

Then tap the panel, or wait for its next update. The command ends when the Kindle reports that the new version is running. `private/config.txt` is always sent along, so this is also the way to change the settings.

On a Mac, allow incoming connections if the system asks. The port can be changed with the variable `PORT`.

## How it stays safe

- The Kindle accepts only packages signed with your private key, and only a higher build number than it has.
- The new version has to draw a picture first. If it fails, the old one stays.
- The previous version stays on the Kindle as `weatherpanel.old`.
- Choices made on the screen survive the update.

The package travels unencrypted, so others on your network could read your `config.txt`. Do not put passwords into it.

## Log and battery

When the Kindle asks for updates, it also hands over the last 200 lines of its log. `npm run send` and `npm run log` store them in `private/received`, with all battery readings in `battery.csv`. Use `npm run log` to get the log without sending anything.
