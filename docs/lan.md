# Using T3 Code from other devices at home

`host/lan.sh` makes T3 Code available to your phone or another laptop at
`https://<mac name>.local:8443`, without any third-party service:

```
device --HTTPS--> Caddy on the Mac --SSH--> T3 Code on the VM's localhost
```

It's off by default. While it's on, anyone on the same network can load the
page, and T3 Code's pairing is what keeps them out. A paired device can run
agents and terminals in the VM.

## 1. Turn it on (Mac)

```bash
bash host/lan.sh on
brew install qrencode   # optional, for pairing QR codes
```

This installs Caddy with Homebrew if it's missing. Allow incoming connections for Caddy if macOS asks. The command prints the URL,
the path of the certificate to install and its fingerprint.

## 2. Trust the certificate (once per device)

Copy only `root.crt`. **Never copy `root.key`**, which sits next to it: whoever
has it can impersonate any website to your devices.

To put the certificate in your Downloads folder, where it's easier to find:

```bash
cp ~/.local/state/claude-box-lan/caddy/pki/authorities/local/root.crt ~/Downloads/claude-box.crt
```

**Another Mac:** AirDrop `claude-box.crt` to it, then run there:

```bash
openssl x509 -in ~/Downloads/claude-box.crt -noout -fingerprint -sha256   # must match step 1
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain ~/Downloads/claude-box.crt
```

**Android:** copy the file over, ideally by USB. Then open **Settings > Security
& privacy > More security settings > Encryption & credentials > Install a
certificate > CA certificate**. The path varies by manufacturer. Android then
warns that the network may be monitored, which is expected.

## 3. Pair (once per device)

On the Mac, with a different label for each device:

```bash
bash host/lan.sh pair android
bash host/lan.sh pair macbook
```

Open the link, or scan the QR code, on the device within 5 minutes. Use Chrome on
Android: other apps may ignore certificates you installed yourself.

Never click through a certificate warning to use T3 Code. It means the device
doesn't trust the certificate yet, or that something is impersonating your Mac.

## Turning it off

```bash
bash host/lan.sh off
```

Do this before taking the Mac to a network you don't trust. LAN access resumes
after sleep, but stays off after a logout or reboot until you turn it on again.

To remove a lost device's access, run in the VM:

```bash
t3 auth session list
t3 auth session revoke <session-id>
```

To stop using this for good, also remove the certificate from each device.

## Troubleshooting

| Symptom | Fix |
| :--- | :--- |
| Anything | `bash host/lan.sh status` shows the log if T3 Code isn't reachable |
| Works on the Mac, times out elsewhere | Allow Caddy in the macOS firewall, and check that the Wi-Fi doesn't isolate devices (guest networks often do) |
| Android can't find the `.local` name | Reserve an IP for the Mac in your router, set `LAN_HOST` to it in `local/config.sh`, then run `bash host/lan.sh on` again |
| Stopped working after renaming the Mac | `bash host/lan.sh on` again, then pair again at the new URL |
