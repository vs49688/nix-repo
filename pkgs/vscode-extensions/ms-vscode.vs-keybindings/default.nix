{
  lib,
  vscode-utils,
}:

vscode-utils.buildVscodeMarketplaceExtension {
  mktplcRef = {
    name = "vs-keybindings";
    publisher = "ms-vscode";
    version = "0.2.1";
    hash = "sha256-NnLjx3fKldg6DSA4ssUt0Vevm1w8KnjEZTINZxqM7cA=";
  };

  meta = {
    description = "Visual Studio Keymap";
    homepage = "https://github.com/Microsoft/vscode-vs-keybindings";
    license = lib.licenses.mit;
  };
}
