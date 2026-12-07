{ pkgs, ... }:

{
  # Required by arborium
  env.CC_wasm32_unknown_unknown = "${pkgs.llvmPackages.clang-unwrapped}/bin/clang";

  packages = with pkgs; [
    just
    jq

    lld
    cargo-audit
    cargo-deny
    cargo-release
    cargo-watch
  ];

  # `dx`, wasm-bindgen and wasm-opt at the versions Cargo.lock pins (`just browser-build`).
  dioxus = {
    enable = true;

    cargoLock = ./Cargo.lock;
  };

  languages = {
    rust = {
      enable = true;
      channel = "stable";
      targets = [ "wasm32-unknown-unknown" ];
    };

    javascript = {
      enable = true;
      npm.enable = true;
    };
  };
}
