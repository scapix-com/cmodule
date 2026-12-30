# Prebuilt host tool: downloaded for the build host, never compiled for the target.
# Released as assets of scapix-java-api releases (internal/release_procedure2) when the generator changes:
# version is the newest scapix-java-api release with them (tools/update-recipes.cmake skips releases without assets).

cmodule_recipe(scapix_java
  VERSION 2.4.0
  PACKAGES ScapixJava
  URL https://github.com/scapix-com/scapix-java-api/releases/download/v{version}/scapix_java-{version}-{host}.tar.gz
  HOST_PREBUILT
  HOST_SHA256
    Darwin-arm64=2bee009cbed0fa2df3a3270e46915217317456973bb5b8e4d0b8949f6ecad706
    Darwin-x86_64=0bb35ed75ae8f14012dfd428e5f2ec4c2ee7a6dacff4a5c11210636f025e8d71
    Linux-x86_64=6a0d3ec90897e4e6acbf3e0a9fe52fd2963c1d5525f29e30cd41602b57d846d2
    Windows-AMD64=f5f83e84049123e44be6cb8da766aad92f559fd5d3af78f44f05342e818ce7ed
  LICENSE LicenseRef-Scapix
  EXECUTABLES
    scapix::scapix_java=bin/scapix_java
)
