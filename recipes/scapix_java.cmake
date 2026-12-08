# Prebuilt host tool: downloaded for the build host, never compiled for the target.
# Until scapix_java is released with scapix-java-api, from the last scapix-bin release.

cmodule_recipe(scapix_java
  VERSION 2.6.0
  PACKAGES ScapixJava
  URL https://github.com/scapix-com/scapix-bin/archive/refs/tags/v{version}-{host}.tar.gz
  HOST_PREBUILT
  HOST_SHA256
    Darwin-arm64=da29759159a9b901d42ff8af82a8324af64bcc5a597c4d7a836fe8212ea7d54e
    Darwin-x86_64=140b142e9a5f963229c6514bd8fd7623903e4e555426cab4ae90df672a231f28
    Linux-x86_64=2bd049d9079b740a5de4023cceee69c6e90728d97d33ff7f6a043ba4f4859877
    Windows-AMD64=fd0bcb0a8612e205441ba4a2a4a15342b400868cd625f24259648e6ab3cc2928
  LICENSE LicenseRef-Scapix
  EXECUTABLES
    scapix::scapix_java={host}/scapix_java
)
