// Plasma desktop script: no panels, a wallpaper on every screen, and a
// notifications widget (without one, Plasma shows no notifications).
panels().forEach(function (p) { p.remove(); });

desktops().forEach(function (d) {
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file://@WALLPAPER@");
});

var first = desktops()[0];
if (first.widgets("org.kde.plasma.notifications").length === 0) {
    first.addWidget("org.kde.plasma.notifications", 32, 16, 80, 80);
}
