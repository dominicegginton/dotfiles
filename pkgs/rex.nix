{ lib
, stdenv
, fetchurl
, autoPatchelfHook ? null
, makeWrapper
, pam
, zlib
, systemd
, openssl
,
}:

let
  version = "1.0.1";
  commit = "fd6318a2a8b1aeb29f554dc25d55aaaa8febbdb0";

  sources = {
    x86_64-linux = {
      arch = "amd64";
      sha256 = "07f9c2d1b7f036720f781db197dcdb094896aa3e8c201a70cbdb3cebc7be349b";
    };
    aarch64-linux = {
      arch = "arm64";
      sha256 = "192323f46a25b38290ef41477174db49db6eb510d96d9203ddb7a5ebbd3dcd3e";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "Unsupported platform for rex: ${stdenv.hostPlatform.system}");
in

stdenv.mkDerivation {
  pname = "rex";
  inherit version;

  src = fetchurl {
    url = "https://blob.superlogical.com/download/rex/stable/${commit}/rex-linux-${source.arch}.tar.gz";
    inherit (source) sha256;
  };

  nativeBuildInputs = [
    makeWrapper
  ]
  ++ lib.optionals (stdenv.hostPlatform.isLinux && autoPatchelfHook != null) [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    stdenv.cc.cc.lib
    pam
    zlib
    systemd
    openssl
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    if [ -f rex ]; then
      cp -pr rex* $out/bin/
    else
      cp -pr * $out/bin/
    fi
    chmod +x $out/bin/*
    ln -sf rex $out/bin/rex-open
    runHook postInstall
  '';

  meta = with lib; {
    description = "Terminal multiplexer and remote session server";
    longDescription = ''
      Rex combines a native terminal app with a multiplexer and session server.
      Sessions run on a Rex server so they keep going across disconnects and restarts.
    '';
    homepage = "https://www.superlogical.com/rex";
    license = licenses.unfree;
    maintainers = with maintainers; [ dominicegginton ];
    platforms = builtins.attrNames sources;
    mainProgram = "rex";
  };
}
