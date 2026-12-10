{
  config,
  lib,
  ...
}:

let
  secretNames = map (
    clientId: "authelia/oidc-clients/${clientId}"
  ) config.cadance.auth.authelia.oidcVerifierClientIds;
in
{
  sops.secrets = lib.genAttrs secretNames (_: {
    restartUnits = [ "authelia-vs49688.net.service" ];
  });
}
