{
  description = "Checks for the portable Hulk bug-fixing skill";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    llmsend.url = "github:pmarreck/llmsend/yolo";
    llmsend.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, llmsend, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forSystems = nixpkgs.lib.genAttrs systems;
      tools = system: pkgs: [
        pkgs.bash pkgs.coreutils pkgs.git pkgs.jq
        llmsend.packages.${system}.writeNote
      ];
    in {
      checks = forSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          tools = pkgs.runCommand "hulk-portable-tools-test" {
            nativeBuildInputs = tools system pkgs;
          } ''
            mkdir -p test-tree/tests "$TMPDIR/home"
            export HOME="$TMPDIR/home"
            cp -r ${./scripts} test-tree/scripts
            chmod -R u+w test-tree/scripts
            cp ${./tests/portable-tools.bash} test-tree/tests/portable-tools.bash
            patchShebangs test-tree/scripts
            bash test-tree/tests/portable-tools.bash
            touch "$out"
          '';
        });
      devShells = forSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in { default = pkgs.mkShell { packages = tools system pkgs; }; });
    };
}
