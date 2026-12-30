# Chroma packages

Install [`chroma`](https://github.com/chrom-ar/chroma-cli), Chroma's
command-line tool. Its package is `chroma-cli`, since distributions
already have an unrelated `chroma`; the command is `chroma`.

> The same repositories also carry
> [`hkr-connector`](https://github.com/chrom-ar/hkr-connector), which lets
> HKr test a network from the inside: `sudo apt install hkr-connector` or
> `sudo dnf install hkr-connector` once the repository is added below.
>
> And [`vora`](https://github.com/chrom-ar/vora-cli), Vora's command-line
> tool: `curl -fsSL https://packages.chrom.ar/vora/install.sh | sh`, or
> `sudo apt install vora` / `sudo dnf install vora` once the repository
> is added below.

## macOS and Linux

```sh
curl -fsSL https://packages.chrom.ar/chroma/install.sh | sh
```

Run it again to upgrade. It checks that we signed the release, with
`ssh-keygen` (OpenSSH 8.1 or later), against [these keys](release-keys).

## Debian, Ubuntu

```sh
curl -fsSL https://packages.chrom.ar/chroma.gpg | sudo tee /usr/share/keyrings/chroma.gpg >/dev/null
echo "deb [signed-by=/usr/share/keyrings/chroma.gpg] https://packages.chrom.ar/apt stable main" | sudo tee /etc/apt/sources.list.d/chroma.list
sudo apt update && sudo apt install chroma-cli
```

Upgrade with `sudo apt update && sudo apt upgrade`.

## Fedora, RHEL

```sh
sudo curl -fsSLo /etc/yum.repos.d/chroma.repo https://packages.chrom.ar/rpm/chroma.repo
sudo dnf install chroma-cli
```

Upgrade with `sudo dnf upgrade`.

## openSUSE

```sh
sudo zypper addrepo https://packages.chrom.ar/rpm/chroma.repo
sudo zypper install chroma-cli
```

Upgrade with `sudo zypper update`.

## Uninstall

```sh
# Debian, Ubuntu
sudo apt remove chroma-cli
sudo rm /etc/apt/sources.list.d/chroma.list /usr/share/keyrings/chroma.gpg

# Fedora, RHEL
sudo dnf remove chroma-cli
sudo rm /etc/yum.repos.d/chroma.repo

# openSUSE
sudo zypper remove chroma-cli
sudo zypper removerepo chroma
```

Packages are signed with `Chroma <admin@chrom.ar>`, fingerprint
`FD24 0EB1 547C AD72 738C  591C 7580 7290 02DC 21A9`.
