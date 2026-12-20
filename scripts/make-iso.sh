#!/bin/bash
# make-iso.sh - runs INSIDE the Artix build container (see Dockerfile/build.sh).
# 1) builds the custom [glue] package repo from packages/
# 2) assembles the artools iso profile
# 3) runs buildiso to produce the ISO into /out
set -euo pipefail

ROOT=/glue
REPO=$ROOT/repo/x86_64           # local pacman repo (db + packages)
OUT=/out

echo ">>> [1/4] refresh keyrings"
pacman -Sy --noconfirm --needed artix-keyring cachyos-keyring || true
pacman-key --populate artix cachyos 2>/dev/null || true
# the persisted [glue] repo is signed with this key
pacman-key --add "$ROOT/packages/glue-keyring/glue.gpg" >/dev/null 2>&1 &&
    pacman-key --lsign-key "$(gpg --show-keys --with-colons "$ROOT/packages/glue-keyring/glue.gpg" |
        awk -F: '/^fpr/{print $10; exit}')" >/dev/null 2>&1 || true

echo ">>> [2/4] build custom packages -> [glue] repo"
mkdir -p "$REPO"
# stage pacman.conf next to the installer PKGBUILD (makepkg can't take ../.. paths)
cp "$ROOT/repo/pacman.conf" "$ROOT/packages/glue-installer/pacman.conf"
# same for the handheld edition's tree (bench output stays behind)
rm -rf "$ROOT/packages/glue-handheld/handheld"
cp -a "$ROOT/handheld" "$ROOT/packages/glue-handheld/handheld"
rm -rf "$ROOT/packages/glue-handheld/handheld/tests/out"
chown -R builder:builder "$ROOT/repo" "$ROOT/packages"
# Register the (initially empty) [glue] repo with the build container's
# pacman BEFORE building: later packages in the loop depend on earlier ones
# (imperative-qs needs swww + matugen), and makepkg --syncdeps resolves deps
# through pacman. Refresh the repo db after each package.
repo-add -q "$REPO/glue.db.tar.gz" 2>/dev/null || true
grep -q '^\[glue\]' /etc/pacman.conf || cat >> /etc/pacman.conf <<EOF

[glue]
SigLevel = Never
Server = file://$REPO
EOF
pacman -Sy --noconfirm >/dev/null 2>&1 || true

# quickshell-based bars (glue-bar, imperative-qs + its swww/matugen deps)
# are no longer built: quickshell was dropped from the catalog and the ISO.
# order matters: lib32-mangohud needs lib32-glew, glueqs needs gluewc, both from [glue]
# signing key mounted by build.sh: every package gets a detached signature
# and the database is signed, so installed systems can require signatures
# (only the signing commands see this GnuPG home, pacman keeps its own)
SIGN_KEY=""
SIGN_HOME=/tmp/glue-gnupg
if [ -d /glue-sign ]; then
    rm -rf "$SIGN_HOME"; cp -r /glue-sign "$SIGN_HOME"; chmod 700 "$SIGN_HOME"
    SIGN_KEY=$(GNUPGHOME=$SIGN_HOME gpg --list-secret-keys --with-colons | awk -F: '/^fpr/{print $10; exit}')
    echo "    signing with $SIGN_KEY"
fi
sign_pkgs() {
    [ -n "$SIGN_KEY" ] || return 0
    for f in "$REPO"/*.pkg.tar.zst.sig; do
        [ -f "${f%.sig}" ] || rm -f "$f"
    done
    for f in "$REPO"/*.pkg.tar.zst; do
        [ -f "$f.sig" ] && [ "$f.sig" -nt "$f" ] && continue
        GNUPGHOME=$SIGN_HOME gpg --batch --yes --pinentry-mode loopback --passphrase '' \
            -u "$SIGN_KEY" --detach-sign --no-armor "$f"
    done
}

# glue-keyring first: everything after it is signed with that key.
# ctify, spotc (with librespot) and creader are optional apps of the repo,
# not installed on the ISO.
for pkg in glue-keyring glue-zsh glue-branding glue-settings glue-boot glue-security glue-server glue-epic st-glue nvwm proton-ge-custom-bin \
           scx-scheds ananicy-cpp lib32-glew lib32-mangohud cage scenefx gluewc glueqs noctalia-shell gluemac gluewin \
           inter-font ttf-roboto-flex macshell \
           ttf-material-symbols-variable ttf-rubik-vf ttf-google-sans-flex ttf-readex-pro otf-space-grotesk \
           swappy libcava qt6-m3shapes python-materialyoucolor matugen caelestia-cli caelestia-shell \
           wlogout ii-vynx glue-hyprland xdg-desktop-portal-wlr \
           pahole calamares glue-apps glue-welcome glue-installer glue-calamares-config python-pyroute2 glue-handheld \
           librespot spotc ctify creader; do
    # GLUE_PKGS="a b" rebuilds only those; the rest come from the persisted repo
    if [ -n "${GLUE_PKGS:-}" ] && ls "$REPO/$pkg"-[0-9r]*.pkg.tar.* >/dev/null 2>&1; then
        case " $GLUE_PKGS " in *" $pkg "*) ;; *) echo "    -- $pkg (kept)"; continue ;; esac
    fi
    echo "    -- $pkg"
    rm -f "$REPO/$pkg"-[0-9r]*.pkg.tar.zst "$REPO/$pkg"-[0-9r]*.pkg.tar.zst.sig
    # a rebuild with the same version must not meet the old copy in the cache
    rm -f /var/cache/pacman/pkg/"$pkg"-[0-9r]*.pkg.tar.zst /var/cache/pacman/pkg/"$pkg"-[0-9r]*.pkg.tar.zst.sig
    ( cd "$ROOT/packages/$pkg" && \
      sudo -u builder --preserve-env=GLUEWC_SRC,GLUEMAC_SRC,MACSHELL_SRC makepkg -f --syncdeps --noconfirm --skippgpcheck )
    cp "$ROOT/packages/$pkg"/*.pkg.tar.zst "$REPO"/ 2>/dev/null || true
    # GitHub release assets cannot hold the epoch's ':'; pacman downloads the db's file name
    for f in "$REPO"/*:*.pkg.tar.zst; do [ -e "$f" ] && mv "$f" "$(printf %s "$f" | tr : .)"; done
    # the database is re-signed once at the end; until then it is unsigned
    rm -f "$REPO"/glue.db.tar.gz.sig "$REPO"/glue.files.tar.gz.sig /var/lib/pacman/sync/glue.db.sig
    repo-add -q "$REPO/glue.db.tar.gz" "$REPO"/*.pkg.tar.zst >/dev/null 2>&1 || true
    pacman -Sy --noconfirm >/dev/null 2>&1 || true
done
sign_pkgs
rm -f "$REPO"/glue.db* "$REPO"/glue.files*
if [ -n "$SIGN_KEY" ]; then
    GNUPGHOME=$SIGN_HOME repo-add -q --sign --key "$SIGN_KEY" "$REPO/glue.db.tar.gz" "$REPO"/*.pkg.tar.zst
else
    repo-add -q "$REPO/glue.db.tar.gz" "$REPO"/*.pkg.tar.zst
fi
# a same-version rebuild from an earlier run must not be installed from the cache
for f in "$REPO"/*.pkg.tar.zst; do
    c=/var/cache/pacman/pkg/${f##*/}
    # a stale .sig next to an identical package fails the check too
    { [ -f "$c" ] && ! cmp -s "$f" "$c"; } || { [ -f "$c.sig" ] && ! cmp -s "$f.sig" "$c.sig"; } && rm -f "$c" "$c.sig"
done

# make the [glue] repo visible to buildiso's pacman
install -Dm644 "$ROOT/repo/pacman.conf" /etc/pacman.conf
sed -i "s|file:///usr/share/glue/repo|file://$REPO|" /etc/pacman.conf
# build-host only: keep pacman's scriptlet sandbox off (this is the container's
# config, not the target's - the installed system keeps the stock sandbox).
grep -q '^DisableSandbox' /etc/pacman.conf || sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
pacman -Sy --noconfirm || true
# every kernel's headers must resolve with the repo order an install uses
pacman -Sp linux-cachyos-headers linux-cachyos-deckify-headers linux-zen-headers linux-cachyos-eac-headers >/dev/null || {
    echo "!! kernel headers do not resolve against [glue] + Artix + [cachyos]" >&2; exit 1; }
# glue-welcome ships a copy of the catalog: a catalog change needs its pkgrel bumped
bsdtar -xOf "$(ls "$REPO"/glue-welcome-*.pkg.tar.zst | sort -V | tail -1)" usr/share/glue/catalog.json |
    cmp -s - "$ROOT/packages/glue-installer/catalog/catalog.json" || {
    echo "!! glue-welcome has an old catalog.json: bump its pkgrel" >&2; exit 1; }

# buildiso installs the live rootfs with ITS OWN pacman config
# (/usr/share/artools/pacman.conf.d/iso-*-x86_64.conf), not /etc/pacman.conf -
# so our custom [glue] repo and [cachyos] must be added there too, or the
# rootfs install fails with "target not found". SigLevel is relaxed for the
# build only; the installed target keeps proper signature checking.
for isoconf in /usr/share/artools/pacman.conf.d/iso*-x86_64.conf; do
    [ -f "$isoconf" ] || continue
    grep -q '^\[glue\]' "$isoconf" && continue
    # Steam lives in Artix's multilib
    [ "${GLUE_EDITION:-}" = handheld ] && printf '\n[lib32]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$isoconf"
    cat >> "$isoconf" <<EOF

[cachyos]
SigLevel = Optional TrustAll
Include = /etc/pacman.d/cachyos-mirrorlist
EOF
    # [glue] before every other repo, as on the installed system
    sed -i "0,/^\[system\]/s||[glue]\nSigLevel = Optional TrustAll\nServer = file://$REPO\n\n[system]|" "$isoconf"
    grep -q '^\[glue\]' "$isoconf" || { echo "no [glue] in $isoconf" >&2; exit 1; }
done

if [ "${GLUE_REPO_ONLY:-0}" = 1 ]; then
    echo ">>> repository updated in $REPO (no ISO: GLUE_REPO_ONLY=1)"
    exit 0
fi

echo ">>> [3/4] assemble iso profile"
# start from the official artix iso-profiles, layer our 'glue' profile on top
PROFILES=/usr/share/artools/iso-profiles
[ -d "$PROFILES" ] || PROFILES=$(buildiso -q 2>/dev/null; echo /usr/share/artools/iso-profiles)
git clone --depth=1 https://gitea.artixlinux.org/artix/iso-profiles "$PROFILES" 2>/dev/null || true
cp -r "$ROOT/iso-profile/glue" "$PROFILES/glue"
if [ "${GLUE_EDITION:-}" = handheld ]; then
    # handheld edition: Steam + device support, the console-style live desktop, hhd running
    sed -i "/^    - glue-branding\$/r $ROOT/iso-profile/handheld/packages" "$PROFILES/glue/profile.yaml"
    sed -i 's/^    - NetworkManager$/&\n    - hhd\n    - glue-padd/' "$PROFILES/glue/profile.yaml"
    cp -a "$ROOT/iso-profile/handheld/root-overlay/." "$PROFILES/glue/root-overlay/"
    # the live user drives uinput (the pad's mouse mode); artools hardcodes the groups
    sed -i 's/local -r grps="users,/&input,/' /usr/share/artools/lib/iso/config.sh
    grep -q 'grps="users,input,' /usr/share/artools/lib/iso/config.sh &&
        grep -q '^    - glue-handheld$' "$PROFILES/glue/profile.yaml" &&
        grep -q '^    - hhd$' "$PROFILES/glue/profile.yaml" &&
        grep -q '^    - glue-padd$' "$PROFILES/glue/profile.yaml" || {
        echo "!! could not apply the handheld edition to the profile" >&2; exit 1; }
fi

# carry the built repo + pacman.conf into the live root so the installed
# system (and the live installer) can pull our packages
DEST="$PROFILES/glue/root-overlay/usr/share/glue"
mkdir -p "$DEST"
cp -a "$REPO" "$DEST/repo"
install -Dm644 "$ROOT/repo/pacman.conf" "$DEST/pacman.conf"

echo ">>> [4/4] buildiso"
mkdir -p "$OUT"
# Write the finished ISO under the bind-mounted /var/lib/artools so it survives
# the --rm container (artools' default ISO_POOL is $HOME/artools-workspace/iso,
# which is ephemeral). buildiso reads ISO_POOL from artools-iso.conf.
ISO_POOL=/var/lib/artools/iso
mkdir -p "$ISO_POOL"
if grep -q '^[#[:space:]]*ISO_POOL=' /etc/artools/artools-iso.conf; then
    sed -i "s|^[#[:space:]]*ISO_POOL=.*|ISO_POOL=$ISO_POOL|" /etc/artools/artools-iso.conf
else
    echo "ISO_POOL=$ISO_POOL" >> /etc/artools/artools-iso.conf
fi
# De-Artix the ISO identity: buildiso hardcodes the volume label "ARTIX_YYYYMM"
# and prefixes the filename with "artix". Label -> GLUE_, and drop the
# prefix so the file is just "glue-runit-...". (appid / publisher already
# come from our Glue os-release.)
sed -i 's/iso_label="ARTIX_/iso_label="GLUE_/' /usr/bin/buildiso
sed -i 's/local vars=("artix")/local vars=()/' /usr/bin/buildiso
# the ISO's EFI partition label is what firmware boot menus show for the stick
sed -i 's/mkfs.fat -n ARTIX_EFI/mkfs.fat -n GLUE_EFI/' /usr/share/artools/lib/iso/grub.sh
grep -q 'mkfs.fat -n GLUE_EFI' /usr/share/artools/lib/iso/grub.sh || {
    echo "!! artools no longer labels the EFI image ARTIX_EFI; check grub.sh" >&2; exit 1; }

# clear stale ISOs from the (persistent) pool so only this build's ISO remains
rm -f "$ISO_POOL"/glue/*.iso 2>/dev/null || true

buildiso -p glue -i runit || {
    echo "!! buildiso failed — check artools version / profile keys" >&2
    exit 1
}
# the installer must load: world's calamares 3.4.2-5 linked a kpmcore soname that was gone
live=/var/lib/artools/buildiso/glue/artix
[ -f "$live/rootfs/usr/bin/calamares" ] || { echo "!! no calamares in the live rootfs" >&2; exit 1; }
for f in "$live"/rootfs/usr/bin/calamares "$live"/rootfs/usr/lib/libcalamares*.so.*.* "$live"/rootfs/usr/lib/calamares/modules/*/*.so; do
    [ -f "$f" ] || continue
    for so in $(objdump -p "$f" | awk '/NEEDED/{print $2}'); do
        [ -e "$live/rootfs/usr/lib/$so" ] || [ -e "$live/livefs/usr/lib/$so" ] || {
            echo "!! ${f#"$live"/} needs $so, which is not on the ISO" >&2; exit 1; }
    done
done
# start with a clean out/ so old/renamed ISOs don't pile up and confuse which
# file to flash, then copy this build's ISO out
rm -f "$OUT"/*.iso 2>/dev/null || true
find "$ISO_POOL" /var/lib/artools /root/artools-workspace /var/cache/artools \
    -name '*.iso' -exec cp -v {} "$OUT/" \; 2>/dev/null || true
if [ "${GLUE_EDITION:-}" = handheld ]; then
    for f in "$OUT"/*.iso; do mv -v "$f" "${f%.iso}-handheld.iso"; done
fi
echo ">>> ISO(s) in $OUT:"; ls -lh "$OUT" || true
