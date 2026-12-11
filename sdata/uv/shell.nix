{ pkgs ? import <nixpkgs> {} }:
pkgs.mkShell {
  buildInputs = with pkgs; [
    python312
    pkg-config
    meson
    ninja
    cairo
    dbus
    dbus-glib
    glib
  ];
}
