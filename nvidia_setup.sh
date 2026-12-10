cd "$(dirname "$0")"

DRY=
[ "$1" = dry ] && DRY=1

# In dry mode, print each command instead of running it.
run() {
    if [ -n "$DRY" ]; then echo "    $*"; else "$@"; fi
}

echo "==> Enabling RPM Fusion"
run sudo dnf install \
    https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
    https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm

echo "==> Updating system"
run sudo dnf upgrade --refresh

# The driver is built for the running kernel, so it must be the newest one.
latest=$(rpm -q --last kernel 2>/dev/null | head -1 | awk '{print $1}' | sed 's/^kernel-//')
if [ -n "$latest" ] && [ "$latest" != "$(uname -r)" ]; then
    echo "==> A newer kernel ($latest) was installed. Reboot, then run this script again."
    [ -z "$DRY" ] && exit 0
fi

if mokutil --sb-state 2>/dev/null | grep -q enabled; then
    echo "==> Secure Boot is on: setting up a signing key"
    run sudo dnf install kmodtool akmods mokutil openssl
    run sudo kmodgenca -a
    if ! mokutil --test-key /etc/pki/akmods/certs/public_key.der 2>/dev/null | grep -q 'already enrolled'; then
        echo "==> Importing key. Choose a one-time password; you'll type it once after rebooting."
        run sudo mokutil --import /etc/pki/akmods/certs/public_key.der
        MOK=1
    fi
fi

echo "==> Installing NVIDIA driver, CUDA/NVENC support, and VA-API video decoding"
run sudo dnf install akmod-nvidia xorg-x11-drv-nvidia-cuda libva-nvidia-driver

echo "==> Building the kernel module (takes a few minutes)"
run sudo akmods --force
[ -z "$DRY" ] && echo "    built version: $(modinfo -F version nvidia 2>/dev/null || echo 'NOT FOUND, check: sudo journalctl -u akmods')"

echo "==> Done. Reboot to load the driver."
if [ -n "$MOK" ]; then
    echo "    On the blue MOK screen after reboot: Enroll MOK -> Continue -> Yes -> type your password -> Reboot."
fi
