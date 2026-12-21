# dip-liquid-mx:  develop dip-liquid-mx  (= nix develop ~/nixos#dip-liquid-mx)
#
# Python with native builds: its pip install compiles C extensions (lxml and
# xmlsec with --no-binary, for SAML) and uses manylinux wheels (psycopg-binary,
# cryptography, pydantic-core). On NixOS neither works in a plain shell: no
# compiler headers, and wheels don't find libstdc++/zlib. Create the venv in
# here (python -m venv .venv / uv venv), and start claude in here too, so its
# commands get the same environment.
#
# Extensions built in here keep working outside it: the linker records the
# store paths of the libraries they use.
{ pkgs }:
pkgs.mkShell {
  name = "dip-liquid-mx";

  nativeBuildInputs = with pkgs; [
    python314
    uv
    pkg-config
    libtool
  ];

  # Headers and pkg-config files (xml2-config, xmlsec1, ...) for pip builds
  buildInputs = with pkgs; [
    libxml2
    libxslt
    xmlsec
    openssl
    zlib
    libffi
  ];

  # What manylinux wheels expect from the system
  LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath (with pkgs; [
    stdenv.cc.cc.lib
    zlib
    libxml2
    libxslt
    xmlsec
    openssl
  ]);
}
