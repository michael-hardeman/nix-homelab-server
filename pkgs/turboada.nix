# TurboAda (`ta`): a single C file, built here with no third-party build tooling.
#
# At run time `ta` needs:
#   - libLLVM, which it dlopen()s  -> pinned with TURBOADA_LLVM_LIB
#   - a C driver (cc) to link      -> put on its PATH
#   - its three runtime .ada files -> found beside the real executable
{ lib, stdenv, fetchgit, makeWrapper, llvmPackages, binutils }:

stdenv.mkDerivation {
  pname = "turboada";
  version = "1.7-unstable-2026-12-05";

  # Sparse checkout: the repository carries ~150 MB of game assets and zips
  # that the compiler does not need.
  src = fetchgit {
    url = "https://github.com/AdaDoom3/TurboAda";
    rev = "4892b3c8f640a9e0dcffc2505109c6e62e0695bf";
    sparseCheckout = [
      "turboada.c"
      "turboada-runtime.ada"
      "turboada-runtime-legacy.ada"
      "turboada-runtime-apis.ada"
    ];
    hash = "sha256-9bv8iP3C/8Sn0ODnGBpQ+ZLRV+cLdfqlKkhijxKRT/o=";
  };

  nativeBuildInputs = [ makeWrapper ];

  # Same flags as the upstream makefile's Linux release build, minus
  # -march=native so the result does not depend on the build machine.
  buildPhase = ''
    runHook preBuild
    $CC -O3 -Wall -g0 -std=gnu17 -flto=auto -o ta turboada.c -lpthread -ldl
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/libexec/turboada $out/bin
    cp ta turboada-runtime*.ada $out/libexec/turboada/
    makeWrapper $out/libexec/turboada/ta $out/bin/ta \
      --set-default TURBOADA_LLVM_LIB ${llvmPackages.libllvm.lib}/lib/libLLVM.so \
      --prefix PATH : ${lib.makeBinPath [ stdenv.cc binutils ]}
    runHook postInstall
  '';

  meta = {
    description = "Ada compiler written in C, with an LLVM backend";
    homepage = "https://github.com/AdaDoom3/TurboAda";
    platforms = lib.platforms.linux;
    mainProgram = "ta";
  };
}
