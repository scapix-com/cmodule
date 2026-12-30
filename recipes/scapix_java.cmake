# Prebuilt host tool: downloaded for the build host, never compiled for the target.
# Released as assets of scapix-java-api releases (internal/release_procedure2) when the generator changes:
# version is the newest scapix-java-api release with them (tools/update-recipes.cmake skips releases without assets).

cmodule_recipe(scapix_java
  VERSION 2.5.0
  PACKAGES ScapixJava
  URL https://github.com/scapix-com/scapix-java-api/releases/download/v{version}/scapix_java-{version}-{host}.tar.gz
  HOST_PREBUILT
  HOST_SHA256
    Darwin-arm64=1a184ce6cf5702b19bd09d4e83c35717c066c710bb300906db0dbdc72cbc691a
    Darwin-x86_64=c102b940ad58e1d241cdf0e4235410c6a4a9d62aca04f257d5ef3f588632b075
    Linux-x86_64=103d75b04dcec838b5447c6440b4fe94406180a237b5cbb3464aa28ba5fe0300
    Windows-AMD64=9f5073c7196de3d975802ff45cf87e244a656ad14acf1ed2080bd44cc1ab5677
  LICENSE LicenseRef-Scapix
  EXECUTABLES
    scapix::scapix_java=bin/scapix_java
)
