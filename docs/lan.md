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

This installs Caddy with Homebrew if it's missing. Allow incoming connections
for Caddy if macOS asks. The command prints the URL, the path of the certificate
to install and its fingerprint. To see them again later:

```bash
bash host/lan.sh status   # the URL
openssl x509 -noout -fingerprint -sha256 \
  -in ~/.local/state/claude-box-lan/caddy/pki/authorities/local/root.crt
```

## 2. Trust the certificate (once per device)

Put a copy of the certificate in a folder of its own:

```bash
mkdir -p ~/cert-share
cp ~/.local/state/claude-box-lan/caddy/pki/authorities/local/root.crt ~/cert-share/claude-box.crt
```

The certificate isn't secret, but **never copy `root.key`**, which sits next to
the original: whoever has it can impersonate any website to your devices.

### Android

1. On the Mac, share the folder over Wi-Fi. Everything in it is visible to the
   network, so it should only contain the certificate:

   ```bash
   echo "http://$(ipconfig getifaddr en0):8000/claude-box.crt"   # no IP? try en1
   python3 -m http.server 8000 --directory ~/cert-share
   ```

2. On the phone, on the same Wi-Fi, open the printed URL in Chrome and keep the
   file if Chrome warns about it. Then press Ctrl-C on the Mac to stop sharing.
3. In the phone's settings, open **Security & privacy > More security settings >
   Encryption & credentials > Install a certificate > CA certificate**, tap
   **Install anyway** and pick the file. The path varies by manufacturer;
   searching the settings for "certificate" helps. Don't pick the VPN or Wi-Fi
   certificate types.
4. Check it straight away, as the download wasn't encrypted: in **Encryption &
   credentials > Trusted credentials > User**, tap the Caddy certificate and
   compare its SHA-256 fingerprint with the one from step 1. If it differs,
   remove the certificate.

Android then warns that the network may be monitored, which is expected.

### Another Mac

AirDrop `~/cert-share/claude-box.crt` to it, then run there:

```bash
openssl x509 -in ~/Downloads/claude-box.crt -noout -fingerprint -sha256   # must match step 1
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain ~/Downloads/claude-box.crt
```

The second command is what makes macOS trust the certificate: a matching
fingerprint isn't enough. If you use Firefox, quit and reopen it afterwards.

### Clean up

Once your devices trust the certificate, run on the Mac:

```bash
rm -r ~/cert-share
```

## 3. Pair (once per browser)

1. On the device, open the URL from step 1 (`https://<mac name>.local:8443`) in
   the browser you plan to use. T3 Code should load without a certificate
   warning. If not, see [Troubleshooting](#troubleshooting).
2. On the Mac, create a link, with a different label for each device:

   ```bash
   bash host/lan.sh pair android
   ```

3. Within 5 minutes, open the link or scan the QR code on the device. Scanning
   opens the default browser: to use another one, copy the link and paste it
   there.

Never click through a certificate warning to use T3 Code. It means the browser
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
| "Secure connection failed" in Firefox on Android | Firefox ignores certificates you installed yourself. Use Chrome, or tap the logo in **Settings > About Firefox** 5 times, turn on **Use third party CA certificates** in the **Secret Settings** that appear, and restart Firefox |
| Certificate error in Firefox on a Mac | If Safari shows one too, run the `add-trusted-cert` command from step 2. Otherwise, restart Firefox and check that **Settings > Privacy & Security > Certificates > Allow Firefox to automatically trust third-party root certificates you install** is on. As a last resort, import the file there under **View Certificates > Authorities**, and tick **Trust this CA to identify websites** |
| Android can't find the `.local` name | Reserve an IP for the Mac in your router, set `LAN_HOST` to it in `local/config.sh`, then run `bash host/lan.sh on` again. The certificate stays the same, but pair again at the new URL |
| Stopped working after renaming the Mac | `bash host/lan.sh on` again, then pair again at the new URL |
