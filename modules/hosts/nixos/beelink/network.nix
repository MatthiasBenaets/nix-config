{
  flake.modules.nixos.beelink =
    { config, lib, ... }:
    {
      networking = {
        useDHCP = lib.mkDefault true;
        hostName = config.host.name;
        interfaces = {
          enp1s0.useDHCP = true;
          enp2s0.useDHCP = true;
        };
        enableIPv6 = false;
        defaultGateway = "10.0.10.1";
        # nameservers = [
        #   "10.0.20.4"
        #   "1.1.1.1"
        # ];
        firewall.enable = false;
      };
    };
}
