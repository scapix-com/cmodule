# Prebuilt host tools: downloaded for the build host, never compiled for the target.
# Released as assets of scapix releases (internal/release_procedure2) when the generator changes:
# version is the newest scapix release with them (tools/update-recipes.cmake skips releases without assets).

cmodule_recipe(scapix_bin
  VERSION 2.9.0
  PACKAGES ScapixBin
  URL https://github.com/scapix-com/scapix/releases/download/v{version}/scapix-bin-{version}-{host}.tar.gz
  HOST_PREBUILT
  HOST_SHA256
    Darwin-arm64=73653256e4d6265808041e571bc21a75fbeb354573f13b28602f2e006d3bf009
    Darwin-x86_64=8277786f42cff9ae053d78ce574accd0de1d3736cd999467ffd7e469820d941a
    Linux-x86_64=586b80ac5d1885c1914505c26cf7c59913d8068617fee15ebb8ea60fbe5e643f
    Windows-AMD64=c33a3b8f1570fbf7241a2d5e4e0d7453806c9f01788341bfe92fbb77a6794722
  LICENSE LicenseRef-Scapix
  EXECUTABLES
    scapix::scapix=bin/scapix
)
