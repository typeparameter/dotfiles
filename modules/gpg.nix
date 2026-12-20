{ config, ... }:

{
  programs.gpg = {
    enable = true;
    homedir = "${config.xdg.dataHome}/gnupg";

    settings = {
      keyid-format = "long";
    };
  };

  services.gpg-agent = {
    enable = true;
    enableSshSupport = true;
  };
}
