{ git-hooks, pkgs }:

git-hooks.lib.${pkgs.system}.run {
  src = ../.;
  hooks = {
    check-merge-conflicts.enable = true;
    end-of-file-fixer.enable = true;
    trim-trailing-whitespace.enable = true;
    deadnix.enable = true;
    statix.enable = true;
    nixpkgs-fmt.enable = true;
    actionlint.enable = true;
    prettier = {
      enable = true;
      settings = {
        print-width = 100;
        prose-wrap = "preserve";
      };
      excludes = [
        "infrastructure/tailscale_acl\\.json$"
        "infrastructure/config\\.tf\\.json$"
        "^secrets/.*\\.ya?ml$"
      ];
    };
    gitleaks = {
      enable = true;
      name = "gitleaks";
      entry = "${pkgs.gitleaks}/bin/gitleaks protect --staged --verbose";
      args = [ ];
      pass_filenames = false;
    };
  };
}
