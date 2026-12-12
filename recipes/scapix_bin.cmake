# Prebuilt host tools: downloaded for the build host, never compiled for the target.
# Released as assets of scapix releases (internal/release_procedure2) when the generator changes:
# version is the newest scapix release with them (tools/update-recipes.cmake skips releases without assets).

cmodule_recipe(scapix_bin
  VERSION 2.8.1
  PACKAGES ScapixBin
  URL https://github.com/scapix-com/scapix/releases/download/v{version}/scapix-bin-{version}-{host}.tar.gz
  HOST_PREBUILT
  HOST_SHA256
    Darwin-arm64=6e45308042c424184a760e2cbfe7ddbaed14f1a31fdf2ce19b54a6ac68e9f549
    Darwin-x86_64=68bbc81c819cb326eb6baae7b75055a78f007dd10898dbe142f16a0b160c64f6
    Linux-x86_64=a24c1621ab847670e947117fb69ab64685195bfb3147db9b4b74c59d757ad85a
    Windows-AMD64=3a1db0122f3dbeadba152a155672a635ca4db01d74724196fc7f531e2bed96d7
  LICENSE LicenseRef-Scapix
  EXECUTABLES
    scapix::scapix=bin/scapix
)
