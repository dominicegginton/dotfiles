{ lib
, writeShellScriptBin
, caffeinate ? null
, stdenv
,
}:

writeShellScriptBin "caffinate" (
  if stdenv.isDarwin then
    ''
      caffeinate -d
    ''
  else
    ''
      systemd-inhibit \
        --mode=block \
        --who="manual" \
        --why="stay awake" \
        sleep infinity
    ''
)
