{
  self,
  nixpkgs,
  colmena,
}:
let
  lib = nixpkgs.lib;
  checkPkgs = nixpkgs.legacyPackages.x86_64-linux;
  mkNode =
    nodes: extraModules:
    lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        name = "test";
        inherit nodes;
      };
      modules = [
        colmena.nixosModules.deploymentOptions
        self.nixosModules.default
        {
          boot.loader.grub.devices = [ "nodev" ];
          fileSystems."/" = {
            device = "none";
            fsType = "tmpfs";
          };
          infra.nodeName = "test";
          infra.nodes = nodes;
          infra.sops.secretsDirectory = ./tests/sops;
          sops.validateSopsFiles = false;
          system.stateVersion = "26.11";
        }
      ]
      ++ extraModules;
    };
  baseNode = {
    publicIp = "192.0.2.1";
    vpnIp = "10.100.0.1";
    sshPort = 2222;
    wireguardPublicKey = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  mkEvalCheck =
    name: node:
    let
      drvPath = builtins.unsafeDiscardStringContext node.config.system.build.toplevel.drvPath;
    in
    checkPkgs.runCommand name { } ''
      echo ${lib.escapeShellArg drvPath} > "$out"
    '';
  minimalNode =
    mkNode
      {
        test = baseNode // {
          tags = [ ];
        };
      }
      [
        { infra.wireguard.privateKeyFile = "/tmp/wireguard-private-key"; }
      ];
  inactiveServiceValue = throw "configuration of an inactive service was evaluated";
  inactiveServicesNode =
    mkNode
      {
        test = baseNode // {
          tags = [ "web-server" ];
        };
      }
      [
        {
          infra.acme.issuers = inactiveServiceValue;
          infra.dockerRegistry = {
            url = inactiveServiceValue;
            accounts = inactiveServiceValue;
          };
          infra.filesave.url = inactiveServiceValue;
          infra.gitea = {
            url = inactiveServiceValue;
            registrationEnabled = inactiveServiceValue;
          };
          infra.grafana = {
            url = inactiveServiceValue;
            user = inactiveServiceValue;
          };
          infra.jellyfin.url = inactiveServiceValue;
          infra.joal.url = inactiveServiceValue;
          infra.deluge.url = inactiveServiceValue;
          infra.transmissionSilly.url = inactiveServiceValue;
          infra.qbittorrentSilly.url = inactiveServiceValue;
          infra.sonarrSilly.url = inactiveServiceValue;
          infra.radarrSilly.url = inactiveServiceValue;
          infra.prowlarrSilly.url = inactiveServiceValue;
          infra.kanidm.url = inactiveServiceValue;
          infra.ntfy = {
            url = inactiveServiceValue;
            upstream-base-url = inactiveServiceValue;
          };
          infra.qbittorrent = {
            url = inactiveServiceValue;
            torrentingPort = inactiveServiceValue;
          };
          infra.radarr.url = inactiveServiceValue;
          infra.reposilite.url = inactiveServiceValue;
          infra.sonarr.url = inactiveServiceValue;
          infra.rust-storage-streamer.s3Url = inactiveServiceValue;
          infra.synapse = {
            url = inactiveServiceValue;
            serverName = inactiveServiceValue;
          };
          infra.restic = {
            repository = inactiveServiceValue;
            password = inactiveServiceValue;
            env = inactiveServiceValue;
          };
          infra.sncb-insights = {
            package = inactiveServiceValue;
            url = inactiveServiceValue;
          };
          infra.www.url = inactiveServiceValue;
        }
      ];
  stableServicesNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "backup"
            "grafana"
            "node-metrics"
            "prometheus"
            "web-server"
            "applications/docker-registry"
            "applications/filesave-server"
            "applications/gitea"
            "applications/jellyfin"
            "applications/ntfy"
            "applications/qbittorrent"
            "applications/reposilite"
            "applications/sncb-insights"
            "applications/synapse"
            "applications/www"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
            dnsCredentialsFile = "/run/secrets/acme-test";
          };
          infra.dockerRegistry.accounts = "test:test";
          infra.grafana.password = "test";
          infra.grafana.grafanaSecret = "test";
          infra.jellyfin.url = "https://jellyfin.example.test";
          infra.restic.repository = "local:/tmp/backup";
          infra.restic.password = "test";
          infra.sncb-insights.package = checkPkgs.writeShellScriptBin "sncb-insights" "exit 0";
          infra.synapse = {
            url = "https://matrix.example.test";
            serverName = "example.test";
          };
        }
      ];
  fileSecretsNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "backup"
            "grafana"
            "applications/docker-registry"
          ];
        };
      }
      [
        {
          infra.dockerRegistry.accountsFile = "/run/secrets/docker-registry/accounts";
          infra.grafana.passwordFile = "/run/secrets/grafana/password";
          infra.grafana.grafanaSecretFile = "/run/secrets/grafana/secret";
          infra.restic.repositoryFile = "/run/secrets/restic/repository";
          infra.restic.passwordFile = "/run/secrets/restic/password";
          infra.restic.envFile = "/run/secrets/restic/env";
          infra.wireguard.privateKeyFile = "/run/secrets/wireguard/private";
          infra.rcloneSync.mounts.test = {
            mountPoint = "/mnt/test";
            targetNodes = [ "test" ];
            remoteName = "test";
            configFile = "/run/secrets/rclone/test";
          };
        }
      ];
  grafanaSsoNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "grafana"
            "kanidm"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.grafana = {
            url = "https://grafana.example.test";
            passwordFile = "/run/secrets/grafana/password";
            grafanaSecretFile = "/run/secrets/grafana/secret";
          };
          infra.kanidm.url = "https://auth.example.test";
        }
      ];
  giteaSsoNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/gitea"
            "kanidm"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.gitea.url = "https://git.example.test";
          infra.kanidm.url = "https://auth.example.test";
        }
      ];
  synapseSsoNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/synapse"
            "backup"
            "kanidm"
            "prometheus"
            "web-server"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.kanidm.url = "https://auth.example.test";
          infra.restic = {
            repository = "local:/tmp/backup";
            password = "test";
          };
          infra.synapse = {
            url = "https://matrix.example.test";
            serverName = "example.test";
          };
        }
      ];
  rustStorageStreamerNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/rust-storage-streamer"
            "backup"
            "node-metrics"
            "web-server"
          ];
        };
        metrics = baseNode // {
          publicIp = "192.0.2.2";
          vpnIp = "10.100.0.2";
          wireguardPublicKey = "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=";
          tags = [ "prometheus" ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.restic = {
            repository = "local:/tmp/backup";
            password = "test";
          };
          infra.rust-storage-streamer.s3Url = "https://storage.example.test";
        }
      ];
  qbittorrentNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/qbittorrent"
            "backup"
            "web-server"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.restic = {
            repository = "local:/tmp/backup";
            password = "test";
          };
          infra.qbittorrent = {
            url = "https://qbt.example.test";
            torrentingPort = 62000;
          };
        }
      ];
  delugeNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/deluge"
            "applications/qbittorrent"
            "applications/sonarr-silly"
            "applications/radarr-silly"
            "applications/prowlarr-silly"
            "applications/transmission-silly"
            "applications/qbittorrent-silly"
            "applications/sonarr"
            "applications/radarr"
          ];
        };
        web = baseNode // {
          publicIp = "192.0.2.2";
          vpnIp = "10.100.0.2";
          tags = [ "web-server" ];
        };
      }
      [
        {
          infra.deluge.url = "https://deluge.example.test";
          infra.sonarrSilly.url = "https://sonarr-silly.example.test";
          infra.radarrSilly.url = "https://radarr-silly.example.test";
          infra.prowlarrSilly.url = "https://prowlarr-silly.example.test";
          infra.transmissionSilly.url = "https://transmission-silly.example.test";
          infra.qbittorrentSilly.url = "https://qbittorrent-silly.example.test";
        }
      ];
  sillyAllowedPathsNode = delugeNode.extendModules {
    modules = [
      {
        infra =
          lib.genAttrs
            [
              "deluge"
              "sonarrSilly"
              "radarrSilly"
              "prowlarrSilly"
              "transmissionSilly"
              "qbittorrentSilly"
            ]
            (_: {
              allowPaths = [ "/mnt/silly-media" ];
            });
      }
    ];
  };
  sonarrSillyWithoutDelugeNode = mkNode {
    test = baseNode // {
      tags = [
        "applications/sonarr-silly"
        "applications/radarr-silly"
        "applications/prowlarr-silly"
        "applications/transmission-silly"
        "applications/qbittorrent-silly"
      ];
    };
  } [ ];
  delugeWebNode =
    mkNode
      {
        test = baseNode // {
          tags = [ "web-server" ];
        };
        media = baseNode // {
          publicIp = "192.0.2.2";
          vpnIp = "10.100.0.2";
          tags = [
            "applications/deluge"
            "applications/qbittorrent"
            "applications/sonarr-silly"
            "applications/radarr-silly"
            "applications/prowlarr-silly"
            "applications/transmission-silly"
            "applications/qbittorrent-silly"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.deluge.url = "https://deluge.example.test";
          infra.sonarrSilly.url = "https://sonarr-silly.example.test";
          infra.radarrSilly.url = "https://radarr-silly.example.test";
          infra.prowlarrSilly.url = "https://prowlarr-silly.example.test";
          infra.transmissionSilly.url = "https://transmission-silly.example.test";
          infra.qbittorrentSilly.url = "https://qbittorrent-silly.example.test";
        }
      ];
  joalNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/joal"
            "applications/qbittorrent"
            "backup"
            "web-server"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.restic = {
            repository = "local:/tmp/backup";
            password = "test";
          };
          infra.joal.url = "https://joal.example.test";
        }
      ];
  joalWithoutQbittorrentNode =
    mkNode
      {
        test = baseNode // {
          tags = [ "applications/joal" ];
        };
      }
      [ ];
  qbittorrentSsoNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/joal"
            "applications/qbittorrent"
            "kanidm"
            "web-server"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.kanidm.url = "https://auth.example.test";
          infra.qbittorrent.url = "https://qbt.example.test";
          # JOAL partage le vhost qBittorrent : le auth_request posé au
          # niveau server protège aussi l'UI et le WebSocket sous /joal.
          infra.joal.url = "https://qbt.example.test/joal";
        }
      ];
  servarrNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/qbittorrent"
            "applications/radarr"
            "applications/sonarr"
            "backup"
            "kanidm"
            "prometheus"
            "web-server"
          ];
        };
        metrics = baseNode // {
          publicIp = "192.0.2.2";
          vpnIp = "10.100.0.2";
          wireguardPublicKey = "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=";
          tags = [ "prometheus" ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.kanidm.url = "https://auth.example.test";
          infra.restic = {
            repository = "local:/tmp/backup";
            password = "test";
          };
          infra.radarr.url = "https://radarr.example.test";
          infra.sonarr.url = "https://sonarr.example.test";
        }
      ];
  servarrWithoutSsoNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "applications/radarr"
            "web-server"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.radarr.url = "https://radarr.example.test";
        }
      ];
  rcloneMount = lib.findFirst (
    mount: mount.where == "/mnt/test"
  ) null fileSecretsNode.config.systemd.mounts;
  rcloneConfigService = fileSecretsNode.config.systemd.services.rclone-config-test;
  templateNode = mkNode {
    test = baseNode // {
      tags = [ ];
    };
  } [ ./template/config ];
  wireguardSopsNode = mkNode {
    test = baseNode // {
      tags = [ ];
    };
  } [ ];
  acmeClaimsNode =
    mkNode
      {
        test = baseNode // {
          tags = [ ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.acme.claims.kanidm = {
            names = [ "auth.example.test" ];
            consumer = {
              kind = "service";
              scope = "kanidm";
            };
            restartServices = [ "kanidm.service" ];
          };
          infra.acme.claims.ingress-gitea = {
            names = [ "git.example.test" ];
            consumer = {
              kind = "ingress";
              scope = "nginx";
            };
            coverage = "wildcard";
            group = "nginx";
            reloadServices = [ "nginx.service" ];
          };
          infra.acme.claims.ingress-www = {
            names = [ "example.test" ];
            consumer = {
              kind = "ingress";
              scope = "nginx";
            };
            coverage = "wildcard";
            group = "nginx";
            reloadServices = [ "nginx.service" ];
          };
        }
      ];
  acmeRejectionsNode =
    mkNode
      {
        test = baseNode // {
          tags = [ ];
        };
      }
      [
        {
          infra.acme.issuers = {
            primary.match = {
              suffixes = [ "example.test" ];
              hosts = [ ];
            };
            primary.email = "test@example.test";
            primary.dnsProvider = "ovh";
            other.match = {
              suffixes = [ "example.test" ];
              hosts = [ ];
            };
            other.email = "test@example.test";
            other.dnsProvider = "ovh";
          };
          infra.acme.claims = {
            unresolvable = {
              names = [ "nope.example.org" ];
              consumer.scope = "svc";
            };
            two-names = {
              names = [
                "a.example.test"
                "b.example.test"
              ];
              consumer.scope = "svc";
            };
            ambiguous = {
              names = [ "dup.example.test" ];
              consumer.scope = "svc";
            };
          };
        }
      ];
  failedAssertions = node: map (a: a.message) (lib.filter (a: !a.assertion) node.config.assertions);
  ingressCompilerNode =
    mkNode
      {
        test = baseNode // {
          tags = [ "web-server" ];
        };
      }
      [
        {
          infra.acme.issuers = {
            primary = {
              match.suffixes = [ "example.test" ];
              email = "test@example.test";
              dnsProvider = "ovh";
              dnsCredentialsFile = "/run/secrets/acme-test";
            };
            secondary = {
              match.hosts = [ "special.example.test" ];
              email = "test@example.test";
              dnsProvider = "cloudflare";
              dnsCredentialsFile = "/run/secrets/acme-test2";
            };
          };
          infra.ingress = {
            app = {
              url = "https://app.example.test/prefix";
              proxyTo = "http://127.0.0.1:3000";
              routes.metrics = {
                path = "/metrics";
                nginx.return = "403";
              };
              nginx.extraConfig = "client_max_body_size 2G;";
            };
            app-ws = {
              endpoint.host = "app.example.test";
              endpoint.basePath = "/prefix";
              routes.ws = {
                path = "/ws";
                match = "exact";
                proxyTo = [
                  "http://127.0.0.1:3000"
                  "http://127.0.0.2:3000"
                ];
                forwardPath = "strip-prefix";
              };
            };
            secure = {
              url = "https://secure.example.test";
              proxyTo = "https://10.0.0.1:8443";
            };
            buckets = {
              endpoint.host = "*.s3.example.test";
              routes.main = {
                proxyTo = "http://127.0.0.1:3232";
                nginx.extraConfig = "proxy_set_header X-Bucket $infra_subdomain;";
              };
            };
            special = {
              url = "https://special.example.test";
              proxyTo = "http://127.0.0.1:9999";
            };
          };
        }
      ];
  ingressRejectionsNode =
    mkNode
      {
        test = baseNode // {
          tags = [ "web-server" ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
            dnsCredentialsFile = "/run/secrets/acme-test";
          };
          infra.ingress = {
            plain = {
              url = "http://plain.example.test";
              proxyTo = "http://127.0.0.1:1000";
            };
            dup-a = {
              url = "https://dup.example.test";
              proxyTo = "http://127.0.0.1:1001";
            };
            dup-b = {
              url = "https://dup.example.test";
              proxyTo = "http://127.0.0.1:1002";
            };
            conflict = {
              url = "https://a.example.test";
              endpoint.host = "b.example.test";
              proxyTo = "http://127.0.0.1:1003";
            };
            mixed = {
              url = "https://mixed.example.test";
              routes.main.proxyTo = [
                "http://127.0.0.1:1004"
                "https://127.0.0.1:1005"
              ];
            };
            owned = {
              url = "https://owned.example.test";
              routes.main = {
                proxyTo = "http://127.0.0.1:1006";
                nginx.proxyPass = "http://elsewhere";
              };
            };
            empty-route = {
              url = "https://empty.example.test";
              routes.main = { };
            };
            escape = {
              url = "https://esc.example.test";
              proxyTo = "http://127.0.0.1:1007";
              routes.bad = {
                path = "/../etc";
                nginx.return = "403";
              };
            };
          };
        }
      ];
  grafanaSopsNode =
    mkNode
      {
        test = baseNode // {
          tags = [
            "grafana"
            "kanidm"
          ];
        };
      }
      [
        {
          infra.acme.issuers.primary = {
            match.suffixes = [ "example.test" ];
            email = "test@example.test";
            dnsProvider = "ovh";
          };
          infra.grafana.url = "https://grafana.example.test";
          infra.kanidm.url = "https://auth.example.test";
        }
      ];
  registrySopsNode = mkNode {
    test = baseNode // {
      tags = [ "applications/docker-registry" ];
    };
  } [ ];
  resticSopsNode = mkNode {
    test = baseNode // {
      tags = [ "backup" ];
    };
  } [ ];
  rcloneSopsNode =
    mkNode
      {
        test = baseNode // {
          tags = [ ];
        };
      }
      [
        {
          infra.rcloneSync.mounts.test = {
            mountPoint = "/mnt/test";
            targetNodes = [ "test" ];
            remoteName = "test";
          };
        }
      ];
  assertSecret =
    node: name: file: key:
    let
      secret = node.config.sops.secrets.${name};
    in
    assert secret.path == "/run/secrets/${name}";
    assert secret.sopsFile == file;
    assert secret.key == key;
    true;
  templateParsed = import ./template/flake.nix;
  acmeLib = (import ./nixos/lib/acme.nix { inherit lib; })._module.args.acme;
  acmeTestIssuers = {
    primary.match = {
      suffixes = [ "app.example.com" ];
      hosts = [ ];
    };
    secondary.match = {
      suffixes = [ "other.example.net" ];
      hosts = [ "special.app.example.com" ];
    };
    deep.match = {
      suffixes = [ "s3.app.example.com" ];
      hosts = [ ];
    };
  };
  acmeClaim =
    coverage: scope: names:
    acmeLib.tryResolveClaim {
      issuers = acmeTestIssuers;
      claimName = "test";
      claim = {
        inherit names coverage;
        consumer = {
          kind = "service";
          inherit scope;
        };
      };
    };
in
{
  minimal-module =
    assert minimalNode.config.sops.secrets == { };
    assert minimalNode.config.services.openssh.ports == [ 2222 ];
    mkEvalCheck "minimal-module" minimalNode;
  inactive-service-config = mkEvalCheck "inactive-service-config" inactiveServicesNode;
  stable-services =
    let
      c = stableServicesNode.config;
      wildcardCert = c.security.acme.certs."primary-nginx-wildcard-example-test";
      grafanaDatasources = c.services.grafana.provision.datasources.settings.datasources;
      jellyfinAcl = lib.findFirst (acl: acl.description == "Jellyfin") null c.infra.security.acls;
      jellarrExecStartPre = c.systemd.services.jellarr.serviceConfig.ExecStartPre;
      jellyfinTelemetry = builtins.head c.infra.telemetry.jellyfin;
      jellyfinVhost = c.services.nginx.virtualHosts."jellyfin.example.test";
    in
    # les ingress du nœud convergent vers un seul groupe wildcard local ;
    # la délégation well-known de Synapse apporte le claim d'apex
    assert wildcardCert.domain == "example.test";
    assert wildcardCert.extraDomainNames == [ "*.example.test" ];
    assert wildcardCert.group == "nginx";
    assert builtins.elem "nginx.service" wildcardCert.reloadServices;
    assert wildcardCert.environmentFile == "/run/secrets/acme-test";
    assert c.security.acme.maxConcurrentRenewals == 1;
    assert map (datasource: datasource.name) grafanaDatasources == [ "Prometheus" ];
    assert
      c.services.nginx.virtualHosts."matrix.example.test".useACMEHost
      == "primary-nginx-wildcard-example-test";
    assert c.services.nginx.virtualHosts."matrix.example.test".forceSSL;
    assert c.services.jellarr.enable;
    assert c.services.jellarr.config.system.enableMetrics;
    assert c.services.jellarr.config.base_url == "http://127.0.0.1:8096";
    assert c.services.jellarr.bootstrap.enable;
    assert c.services.jellarr.bootstrap.apiKeyFile == "/run/secrets/jellyfin/jellarr-api-key";
    assert builtins.elem "multi-user.target" c.systemd.services.jellarr.wantedBy;
    assert builtins.elem "jellarr-api-key-bootstrap.service" c.systemd.services.jellarr.after;
    assert builtins.elem "jellyfin.service" c.systemd.services.jellarr-api-key-bootstrap.after;
    assert builtins.length jellarrExecStartPre == 2;
    assert lib.hasInfix "jellarr-wait-ready" (toString (lib.last jellarrExecStartPre));
    assert jellyfinAcl != null;
    assert builtins.elem "prometheus" jellyfinAcl.allowedTags;
    assert jellyfinTelemetry.targets == [ "test:8096" ];
    assert jellyfinTelemetry.labels.host == "test";
    assert jellyfinVhost.locations."/metrics".return == "403";
    mkEvalCheck "stable-services" stableServicesNode;
  file-secrets =
    assert fileSecretsNode.config.sops.secrets == { };
    assert rcloneMount != null;
    assert lib.hasInfix "config=/var/lib/rclone-sync/test/rclone.conf" rcloneMount.options;
    assert builtins.elem "rclone-config-test.service" rcloneMount.requires;
    assert lib.toList rcloneConfigService.serviceConfig.StateDirectory == [ "rclone-sync/test" ];
    assert rcloneConfigService.serviceConfig.StateDirectoryMode == "0700";
    assert rcloneConfigService.serviceConfig.UMask == "0077";
    assert !builtins.hasAttr "rclone-token-test" fileSecretsNode.config.systemd.services;
    mkEvalCheck "file-secrets" fileSecretsNode;
  acme-lib =
    let
      wildcardApex = acmeClaim "wildcard" "nginx" [ "app.example.com" ];
      wildcardChild = acmeClaim "wildcard" "nginx" [ "git.app.example.com" ];
      wildcardDeep = acmeClaim "wildcard" "nginx" [ "bucket.s3.app.example.com" ];
      wildcardExplicit = acmeClaim "wildcard" "nginx" [ "*.s3.app.example.com" ];
      exactAuth = acmeClaim "exact" "kanidm" [ "auth.app.example.com" ];
      hostMatch = acmeClaim "exact" "svc" [ "special.app.example.com" ];
      grouped = acmeClaim "wildcard" "nginx" [
        "app.example.com"
        "git.app.example.com"
      ];
      ambiguous = acmeLib.tryResolveClaim {
        issuers = {
          a.match = {
            suffixes = [ "dup.example.com" ];
            hosts = [ ];
          };
          b.match = {
            suffixes = [ "dup.example.com" ];
            hosts = [ ];
          };
        };
        claimName = "test";
        claim = {
          names = [ "x.dup.example.com" ];
          coverage = "exact";
          consumer = {
            kind = "service";
            scope = "svc";
          };
        };
      };
    in
    # suffixe : apex, enfant et descendant profond du même émetteur
    assert acmeLib.resolveName acmeTestIssuers "app.example.com" == "primary";
    assert acmeLib.resolveName acmeTestIssuers "git.app.example.com" == "primary";
    # le suffixe correspondant le plus long est prioritaire
    assert acmeLib.resolveName acmeTestIssuers "bucket.s3.app.example.com" == "deep";
    # un hôte exact est prioritaire sur les suffixes
    assert acmeLib.resolveName acmeTestIssuers "special.app.example.com" == "secondary";
    # ambiguïté et absence de correspondance rejetées
    assert !ambiguous.ok;
    assert !(acmeClaim "exact" "svc" [ "nope.example.org" ]).ok;
    # couverture wildcard : l'apex rejoint le wildcard de premier niveau
    assert wildcardApex.ok;
    assert wildcardApex.value.certName == "primary-nginx-wildcard-app-example-com";
    assert
      wildcardApex.value.identifiers == [
        "app.example.com"
        "*.app.example.com"
      ];
    # un enfant est promu vers le même groupe, sans le renommer
    assert wildcardChild.value.certName == wildcardApex.value.certName;
    assert wildcardChild.value.identifiers == [ "*.app.example.com" ];
    # un niveau imbriqué crée son propre groupe chez l'émetteur le plus précis
    assert wildcardDeep.value.certName == "deep-nginx-wildcard-s3-app-example-com";
    assert wildcardDeep.value.identifiers == [ "*.s3.app.example.com" ];
    assert wildcardExplicit.value.certName == wildcardDeep.value.certName;
    # claim exact : nom stable, chemins et unités calculés
    assert exactAuth.value.certName == "primary-kanidm-exact-auth-app-example-com";
    assert exactAuth.value.directory == "/var/lib/acme/primary-kanidm-exact-auth-app-example-com";
    assert exactAuth.value.unit == "acme-primary-kanidm-exact-auth-app-example-com.service";
    assert
      exactAuth.value.renewUnit == "acme-order-renew-primary-kanidm-exact-auth-app-example-com.service";
    # un match hôte reste exact même en couverture wildcard
    assert hostMatch.value.certName == "secondary-svc-exact-special-app-example-com";
    # apex + enfant dans un même claim : un seul groupe, identifiants fusionnés
    assert grouped.ok;
    assert grouped.value.certName == wildcardApex.value.certName;
    assert
      grouped.value.identifiers == [
        "app.example.com"
        "*.app.example.com"
      ];
    # rejets : exact multi-noms, exact wildcard, claim multi-émetteurs
    assert
      !(acmeClaim "exact" "svc" [
        "a.app.example.com"
        "b.app.example.com"
      ]).ok;
    assert !(acmeClaim "exact" "svc" [ "*.app.example.com" ]).ok;
    assert
      !(acmeClaim "wildcard" "nginx" [
        "app.example.com"
        "x.other.example.net"
      ]).ok;
    checkPkgs.runCommand "acme-lib" { } ''touch "$out"'';
  grafana-sso =
    assert builtins.hasAttr "grafana" grafanaSsoNode.config.infra.sso;
    assert
      builtins.attrNames grafanaSsoNode.config.infra.sso.grafana.groups == [
        "admins"
        "editors"
        "viewers"
      ];
    assert grafanaSsoNode.config.services.kanidm.provision.enable;
    assert !grafanaSsoNode.config.services.kanidm.provision.autoRemove;
    assert
      grafanaSsoNode.config.services.kanidm.provision.idmAdminPasswordFile
      == "/run/secrets/kanidm/idm-admin-password";
    assert !grafanaSsoNode.config.services.kanidm.provision.groups.grafana_admins.overwriteMembers;
    assert
      grafanaSsoNode.config.services.kanidm.provision.systems.oauth2.grafana.scopeMaps.grafana_viewers
      == [
        "openid"
        "profile"
        "email"
        "groups"
      ];
    assert
      grafanaSsoNode.config.services.kanidm.provision.systems.oauth2.grafana.claimMaps.grafana_role.valuesByGroup.grafana_admins
      == [
        "Admin"
      ];
    assert grafanaSsoNode.config.services.grafana.settings.auth.disable_login_form;
    assert !grafanaSsoNode.config.services.grafana.settings."auth.basic".enabled;
    assert grafanaSsoNode.config.services.grafana.settings."auth.generic_oauth".enabled;
    assert grafanaSsoNode.config.services.grafana.settings."auth.generic_oauth".auto_login;
    assert
      grafanaSsoNode.config.services.grafana.settings."auth.generic_oauth".auth_style == "InParams";
    assert builtins.elem "oidc_client_secret:/run/secrets/sso/grafana-client-secret"
      grafanaSsoNode.config.systemd.services.grafana.serviceConfig.LoadCredential;
    mkEvalCheck "grafana-sso" grafanaSsoNode;
  gitea-sso =
    assert builtins.attrNames giteaSsoNode.config.infra.sso.gitea.groups == [ "users" ];
    assert !giteaSsoNode.config.infra.sso.gitea.pkce;
    assert
      giteaSsoNode.config.infra.sso.gitea.redirectUris == [
        "https://git.example.test/user/oauth2/kanidm/callback"
      ];
    assert giteaSsoNode.config.services.gitea.settings.oauth2_client.ACCOUNT_LINKING == "login";
    assert giteaSsoNode.config.services.gitea.settings.oauth2_client.USERNAME == "preferred_username";
    assert
      giteaSsoNode.config.services.kanidm.provision.systems.oauth2.gitea.allowInsecureClientDisablePkce;
    assert builtins.elem "oidc_client_secret:/run/secrets/sso/gitea-client-secret"
      giteaSsoNode.config.systemd.services.gitea.serviceConfig.LoadCredential;
    assert builtins.elem "kanidm.service" giteaSsoNode.config.systemd.services.gitea.after;
    assert lib.hasInfix "gsub(/^[[:space:]]+" giteaSsoNode.config.systemd.services.gitea.preStart;
    assert lib.hasInfix "admin auth add-oauth" giteaSsoNode.config.systemd.services.gitea.preStart;
    assert lib.hasInfix "admin auth update-oauth" giteaSsoNode.config.systemd.services.gitea.preStart;
    assert assertSecret giteaSsoNode "sso/gitea-client-secret" ./tests/sops/gitea.json
      "oidc_client_secret";
    assert giteaSsoNode.config.sops.secrets."sso/gitea-client-secret".owner == "kanidm";
    assert giteaSsoNode.config.sops.secrets."sso/gitea-client-secret".mode == "0400";
    mkEvalCheck "gitea-sso" giteaSsoNode;
  synapse =
    let
      oidc = builtins.head synapseSsoNode.config.services.matrix-synapse.settings.oidc_providers;
      oauth2 = synapseSsoNode.config.services.kanidm.provision.systems.oauth2.synapse;
      backup = synapseSsoNode.config.services.restic.backups."host-backup";
      serverDelegation =
        synapseSsoNode.config.services.nginx.virtualHosts."example.test".locations."= /.well-known/matrix/server";
    in
    assert builtins.attrNames synapseSsoNode.config.infra.sso.synapse.groups == [ "users" ];
    assert synapseSsoNode.config.infra.sso.synapse.pkce;
    assert
      synapseSsoNode.config.infra.sso.synapse.redirectUris == [
        "https://matrix.example.test/_synapse/client/oidc/callback"
      ];
    assert !oauth2.allowInsecureClientDisablePkce;
    assert oauth2.basicSecretFile == "/run/secrets/sso/synapse-client-secret";
    assert oidc.issuer == "https://auth.example.test/oauth2/openid/synapse/";
    assert oidc.client_secret_path == "/run/credentials/matrix-synapse.service/oidc_client_secret";
    assert oidc.pkce_method == "always";
    assert oidc.allow_existing_users;
    assert !synapseSsoNode.config.services.matrix-synapse.settings.password_config.localdb_enabled;
    assert
      synapseSsoNode.config.services.matrix-synapse.settings.database.args.database == "matrix-synapse";
    assert synapseSsoNode.config.services.matrix-synapse.settings.serve_server_wellknown == false;
    assert synapseSsoNode.config.services.postgresql.enable;
    assert lib.hasInfix "--locale=C" synapseSsoNode.config.systemd.services.postgresql-setup.script;
    assert builtins.elem "oidc_client_secret:/run/secrets/sso/synapse-client-secret"
      synapseSsoNode.config.systemd.services.matrix-synapse.serviceConfig.LoadCredential;
    assert synapseSsoNode.config.infra.ingress.synapse.proxyTo == [ "http://10.100.0.1:8008" ];
    assert
      synapseSsoNode.config.services.nginx.virtualHosts."matrix.example.test".locations."/_synapse/admin".return
      == "403";
    assert
      synapseSsoNode.config.services.nginx.virtualHosts."matrix.example.test".useACMEHost
      == "primary-nginx-wildcard-example-test";
    assert lib.hasInfix "client_max_body_size 100M"
      synapseSsoNode.config.services.nginx.virtualHosts."matrix.example.test".extraConfig;
    assert lib.hasInfix "proxy_read_timeout 600s"
      synapseSsoNode.config.services.nginx.virtualHosts."matrix.example.test".locations."/".extraConfig;
    assert builtins.length synapseSsoNode.config.infra.telemetry.synapse == 1;
    assert (builtins.head synapseSsoNode.config.infra.telemetry.synapse).labels.host == "test";
    assert
      (builtins.head synapseSsoNode.config.infra.telemetry.synapse).metrics_path == "/_synapse/metrics";
    assert (builtins.head synapseSsoNode.config.infra.telemetry.synapse).targets == [ "test:9000" ];
    assert lib.hasInfix "matrix.example.test:443" serverDelegation.return;
    # la délégation apex passe par l'ingress : même groupe wildcard que matrix
    assert
      synapseSsoNode.config.services.nginx.virtualHosts."example.test".useACMEHost
      == "primary-nginx-wildcard-example-test";
    # kanidm consomme son claim exact via LoadCredential et restart
    assert builtins.elem "tls_chain:/var/lib/acme/primary-kanidm-exact-auth-example-test/fullchain.pem"
      synapseSsoNode.config.systemd.services.kanidm.serviceConfig.LoadCredential;
    assert lib.hasInfix "try-restart kanidm.service"
      synapseSsoNode.config.security.acme.certs."primary-kanidm-exact-auth-example-test".postRun;
    assert builtins.elem "/var/lib/matrix-synapse" synapseSsoNode.config.infra.backup.paths;
    assert builtins.elem "/var/lib/matrix-synapse-backup" synapseSsoNode.config.infra.backup.paths;
    assert lib.hasInfix "pg_dump" backup.backupPrepareCommand;
    assert lib.hasInfix "e2e_one_time_keys_json" backup.backupPrepareCommand;
    assert assertSecret synapseSsoNode "synapse/registration-shared-secret" ./tests/sops/synapse.json
      "registration_shared_secret";
    assert assertSecret synapseSsoNode "sso/synapse-client-secret" ./tests/sops/synapse.json
      "oidc_client_secret";
    assert synapseSsoNode.config.sops.secrets."synapse/registration-shared-secret".mode == "0400";
    assert synapseSsoNode.config.sops.secrets."sso/synapse-client-secret".owner == "kanidm";
    assert synapseSsoNode.config.sops.secrets."sso/synapse-client-secret".mode == "0400";
    mkEvalCheck "synapse" synapseSsoNode;
  rust-storage-streamer =
    let
      filesService = rustStorageStreamerNode.config.services.rust-storage-streamer.files;
      s3Service = rustStorageStreamerNode.config.services.rust-storage-streamer.s3;
      filesUnit = rustStorageStreamerNode.config.systemd.services.rust-storage-streamer-files;
      s3Unit = rustStorageStreamerNode.config.systemd.services.rust-storage-streamer-s3;
      metricsUnit = rustStorageStreamerNode.config.systemd.services.rust-storage-streamer-catalog-metrics;
      metricsTimer = rustStorageStreamerNode.config.systemd.timers.rust-storage-streamer-catalog-metrics;
      ingress = rustStorageStreamerNode.config.infra.ingress.rust-storage-streamer-s3;
      nginxLocation =
        rustStorageStreamerNode.config.services.nginx.virtualHosts."storage.example.test".locations."/";
    in
    assert assertSecret rustStorageStreamerNode "rust-storage-streamer/webhooks"
      ./tests/sops/rust-storage-streamer.json
      "webhooks";
    assert filesService.enable;
    assert filesService.listenAddress == "127.0.0.1";
    assert s3Service.enable;
    assert s3Service.listenAddress == "10.100.0.1";
    assert
      filesService.extraArgs == [
        "--frame-size"
        "65536"
      ];
    assert
      s3Service.extraArgs == [
        "--frame-size"
        "65536"
      ];
    assert builtins.elem "webhooks:/run/secrets/rust-storage-streamer/webhooks"
      filesUnit.serviceConfig.LoadCredential;
    assert builtins.elem "webhooks:/run/secrets/rust-storage-streamer/webhooks"
      s3Unit.serviceConfig.LoadCredential;
    assert metricsUnit.serviceConfig.Type == "oneshot";
    assert builtins.elem "/var/lib/node_exporter/textfile_collector"
      metricsUnit.serviceConfig.ReadWritePaths;
    assert lib.hasInfix "/var/lib/rust-storage-streamer-files/catalog.db" metricsUnit.script;
    assert lib.hasInfix "/var/lib/rust-storage-streamer-s3/s3-catalog.db" metricsUnit.script;
    assert lib.hasInfix "s_streamer_catalog_last_success_unixtime" metricsUnit.script;
    assert metricsTimer.timerConfig.OnBootSec == "1m";
    assert metricsTimer.timerConfig.OnUnitActiveSec == "5m";
    assert builtins.elem ./nixos/modules/applications/dashboards/s-streamer.json
      rustStorageStreamerNode.config.infra.grafana.dashboards;
    assert
      (builtins.head rustStorageStreamerNode.config.infra.telemetry.node-metrics).targets
      == [ "test:9100" ];
    assert ingress.proxyTo == [ "http://10.100.0.1:8081" ];
    assert lib.hasInfix "proxy_request_buffering off" ingress.routes.main.nginx.extraConfig;
    assert lib.hasInfix "client_max_body_size 0" nginxLocation.extraConfig;
    assert lib.any (
      rule: rule.port == 8081 && rule.allowedTags == [ "web-server" ]
    ) rustStorageStreamerNode.config.infra.security.acls;
    assert builtins.elem "/var/lib/rust-storage-streamer-files"
      rustStorageStreamerNode.config.infra.backup.paths;
    assert builtins.elem "/var/lib/rust-storage-streamer-s3"
      rustStorageStreamerNode.config.infra.backup.paths;
    mkEvalCheck "rust-storage-streamer" rustStorageStreamerNode;
  qbittorrent =
    let
      netnsUnit = qbittorrentNode.config.systemd.services.qbittorrent-netns;
      qbtUnit = qbittorrentNode.config.systemd.services.qbittorrent;
    in
    assert assertSecret qbittorrentNode "qbittorrent/wg.conf" ./tests/sops/qbittorrent.json "wgConf";
    assert qbittorrentNode.config.sops.secrets."qbittorrent/wg.conf".mode == "0400";
    assert assertSecret qbittorrentNode "qbittorrent/webui-password" ./tests/sops/qbittorrent.json
      "webui_password";
    assert builtins.elem "webui-password:/run/secrets/qbittorrent/webui-password" (
      lib.toList qbtUnit.serviceConfig.LoadCredential
    );
    assert lib.hasInfix "Password_PBKDF2" qbtUnit.preStart;
    assert qbittorrentNode.config.services.qbittorrent.enable;
    assert qbittorrentNode.config.services.qbittorrent.torrentingPort == 62000;
    assert qbtUnit.serviceConfig.NetworkNamespacePath == "/run/netns/qbittorrent";
    assert builtins.elem "/etc/netns/qbittorrent/resolv.conf:/etc/resolv.conf" (
      lib.toList qbtUnit.serviceConfig.BindReadOnlyPaths
    );
    assert builtins.elem "qbittorrent-netns.service" qbtUnit.bindsTo;
    # kill switch : la seule route par défaut du netns passe par le tunnel
    assert lib.hasInfix "route add default dev wg-qbt" netnsUnit.script;
    # le resolv.conf du netns doit rester lisible par l'utilisateur qbittorrent
    assert lib.hasInfix "chmod 0644 /etc/netns/qbittorrent/resolv.conf" netnsUnit.script;
    assert !lib.hasInfix "route add default dev veth" netnsUnit.script;
    assert
      qbittorrentNode.config.systemd.sockets.qbittorrent-webui.listenStreams == [ "10.100.0.1:8080" ];
    assert lib.any (
      rule: rule.port == 8080 && rule.allowedTags == [ "web-server" ]
    ) qbittorrentNode.config.infra.security.acls;
    assert
      qbittorrentNode.config.systemd.services.qbittorrent-exporter.environment.QBITTORRENT_BASE_URL
      == "http://10.200.0.2:8080";
    assert builtins.elem "webui-password:/run/secrets/qbittorrent/webui-password" (
      lib.toList qbittorrentNode.config.systemd.services.qbittorrent-exporter.serviceConfig.LoadCredential
    );
    assert lib.any (
      rule: rule.port == 8090 && rule.allowedTags == [ "prometheus" ]
    ) qbittorrentNode.config.infra.security.acls;
    assert builtins.length qbittorrentNode.config.infra.telemetry.qbittorrent == 1;
    assert (builtins.head qbittorrentNode.config.infra.telemetry.qbittorrent).targets == [
      "test:8090"
    ];
    assert (builtins.head qbittorrentNode.config.infra.telemetry.qbittorrent).labels.host == "test";
    assert builtins.elem ./nixos/modules/applications/dashboards/qbittorrent.json
      qbittorrentNode.config.infra.grafana.dashboards;
    assert qbittorrentNode.config.infra.ingress.qbittorrent.proxyTo == [ "http://10.100.0.1:8080" ];
    assert builtins.elem "/var/lib/qBittorrent" qbittorrentNode.config.infra.backup.paths;
    assert qbittorrentNode.config.infra.qbittorrent.networkNamespace == {
      hostAddress = "10.200.0.1";
      name = "qbittorrent";
      namespaceAddress = "10.200.0.2";
      path = "/run/netns/qbittorrent";
      resolvConf = "/etc/netns/qbittorrent/resolv.conf";
      unit = "qbittorrent-netns.service";
    };
    # sans kanidm : pas de bypass d'auth, le mot de passe reste exigé
    assert !lib.hasInfix "AuthSubnetWhitelist=10.200.0.0/30"
      qbittorrentNode.config.systemd.services.qbittorrent.preStart;
    assert qbittorrentNode.config.infra.oauth2Proxy.apps == { };
    mkEvalCheck "qbittorrent" qbittorrentNode;
  deluge-vpn =
    let
      c = delugeNode.config;
      units = map (name: c.systemd.services.${name}) [
        "deluged"
        "deluge-web"
        "sonarr-silly"
        "radarr-silly"
        "prowlarr-silly"
        "transmission-silly"
        "qbittorrent-silly"
      ];
    in
    assert !(delugeNode.config.sops.secrets ? "deluge/wg.conf");
    assert assertSecret delugeNode "sonarr-silly/api-key" ./tests/sops/sonarr-silly.json "api_key";
    assert assertSecret delugeNode "radarr-silly/api-key" ./tests/sops/radarr-silly.json "api_key";
    assert assertSecret delugeNode "prowlarr-silly/api-key" ./tests/sops/prowlarr-silly.json "api_key";
    assert lib.all (
      unit:
      unit.serviceConfig.NetworkNamespacePath == "/run/netns/qbittorrent"
      && unit.serviceConfig.ProtectSystem == "strict"
      && unit.serviceConfig.ProtectHome
      && builtins.elem "/var/lib:ro" unit.serviceConfig.TemporaryFileSystem
      && builtins.elem "qbittorrent-netns.service" unit.bindsTo
      && builtins.elem "qbittorrent-netns.service" unit.partOf
      && builtins.elem "deluge-vpn-guard.service" unit.partOf
    ) units;
    assert !(builtins.elem "/var/lib/deluge" c.systemd.services.sonarr-silly.serviceConfig.BindPaths);
    assert !(builtins.elem "/var/lib/sonarr-silly" c.systemd.services.deluged.serviceConfig.BindPaths);
    assert c.services.sonarr.enable;
    assert c.services.sonarr.settings.server.port == 8989;
    assert c.systemd.services.sonarr-silly.serviceConfig.StateDirectory == "sonarr-silly";
    assert c.services.radarr.enable;
    assert c.services.radarr.settings.server.port == 7878;
    assert c.systemd.services.radarr-silly.serviceConfig.StateDirectory == "radarr-silly";
    assert !(builtins.elem "/var/lib/radarr" c.systemd.services.radarr-silly.serviceConfig.BindPaths);
    assert c.systemd.sockets.radarr-silly-webui.listenStreams == [ "10.100.0.1:7879" ];
    assert c.infra.ingress.radarr-silly.proxyTo == [ "http://10.100.0.1:7879" ];
    assert c.systemd.services.prowlarr-silly.serviceConfig.BindPaths == [ "/var/lib/prowlarr-silly" ];
    assert c.infra.servarrSilly.mediaGroup.enable;
    assert c.users.groups.media-silly.gid == 2001;
    assert c.users.groups.media.gid == 2000;
    assert lib.all (unit: unit.serviceConfig.SupplementaryGroups == [ "media-silly" ]) units;
    assert lib.all (name: c.users.users.${name}.extraGroups == [ "media-silly" ]) [
      "deluge"
      "sonarr-silly"
      "radarr-silly"
      "prowlarr-silly"
      "transmission-silly"
      "qbittorrent-silly"
    ];
    assert !(builtins.elem "media-silly" c.systemd.services.sonarr.serviceConfig.SupplementaryGroups);
    assert !(builtins.elem "media-silly" c.systemd.services.radarr.serviceConfig.SupplementaryGroups);
    assert c.systemd.sockets.prowlarr-silly-webui.listenStreams == [ "10.100.0.1:9697" ];
    assert c.infra.ingress.prowlarr-silly.proxyTo == [ "http://10.100.0.1:9697" ];
    assert assertSecret delugeNode "transmission-silly/rpc-password" ./tests/sops/deluge.json
      "webui_password";
    assert c.systemd.services.transmission-silly.serviceConfig.StateDirectory == "transmission-silly";
    assert c.systemd.services.transmission-silly.serviceConfig.StateDirectoryMode == "0700";
    assert
      c.systemd.services.transmission-silly.serviceConfig.BindPaths == [
        "/var/lib/transmission-silly"
        "/srv/deluge-media"
      ];
    assert
      c.systemd.services.transmission-silly.serviceConfig.LoadCredential == [
        "rpc-password:/run/secrets/transmission-silly/rpc-password"
      ];
    assert c.systemd.sockets.transmission-silly-webui.listenStreams == [ "10.100.0.1:9091" ];
    assert c.infra.ingress.transmission-silly.proxyTo == [ "http://10.100.0.1:9091" ];
    assert lib.hasInfix "9091" c.networking.nftables.tables.deluge-webui.content;
    assert lib.hasInfix "2770 transmission-silly media-silly" (
      lib.concatStringsSep "\n" c.systemd.tmpfiles.rules
    );
    assert builtins.elem "/var/lib/transmission-silly" c.infra.backup.paths;
    assert !(c.systemd.services ? transmission);
    assert assertSecret delugeNode "qbittorrent-silly/webui-password" ./tests/sops/deluge.json
      "webui_password";
    assert c.systemd.services.qbittorrent-silly.serviceConfig.StateDirectory == "qbittorrent-silly";
    assert c.systemd.services.qbittorrent-silly.serviceConfig.StateDirectoryMode == "0700";
    assert
      c.systemd.services.qbittorrent-silly.serviceConfig.BindPaths == [
        "/var/lib/qbittorrent-silly"
        "/srv/deluge-media"
      ];
    assert
      !(builtins.elem "/var/lib/qBittorrent" c.systemd.services.qbittorrent-silly.serviceConfig.BindPaths);
    assert
      c.systemd.services.qbittorrent-silly.serviceConfig.LoadCredential == [
        "webui-password:/run/secrets/qbittorrent-silly/webui-password"
      ];
    assert c.systemd.sockets.qbittorrent-silly-webui.listenStreams == [ "10.100.0.1:8081" ];
    assert c.systemd.sockets.qbittorrent-webui.listenStreams == [ "10.100.0.1:8080" ];
    assert c.infra.ingress.qbittorrent-silly.proxyTo == [ "http://10.100.0.1:8081" ];
    assert lib.hasInfix "8081" c.networking.nftables.tables.deluge-webui.content;
    assert builtins.elem "/var/lib/qbittorrent-silly" c.infra.backup.paths;
    assert c.services.qbittorrent.enable;
    assert c.systemd.sockets.sonarr-silly-webui.listenStreams == [ "10.100.0.1:8990" ];
    assert c.infra.ingress.deluge.proxyTo == [ "http://10.100.0.1:8112" ];
    assert c.infra.ingress.sonarr-silly.proxyTo == [ "http://10.100.0.1:8990" ];
    assert !(c.sops.secrets ? "deluge/proxy-htpasswd");
    mkEvalCheck "deluge-vpn" delugeNode;
  silly-allowed-paths =
    let
      c = sillyAllowedPathsNode.config;
      names = [
        "deluged"
        "deluge-web"
        "sonarr-silly"
        "radarr-silly"
        "prowlarr-silly"
        "transmission-silly"
        "qbittorrent-silly"
      ];
    in
    assert lib.all (
      name:
      builtins.elem "/mnt/silly-media" c.systemd.services.${name}.serviceConfig.BindReadOnlyPaths
      && !(builtins.elem "/mnt/silly-media" c.systemd.services.${name}.serviceConfig.BindPaths)
      && c.systemd.services.${name}.unitConfig.RequiresMountsFor == [ "/mnt/silly-media" ]
      && !(builtins.elem "/mnt/silly-media"
        delugeNode.config.systemd.services.${name}.serviceConfig.BindReadOnlyPaths
      )
    ) names;
    assert lib.all
      (
        name:
        !(builtins.elem "/mnt/silly-media" (
          lib.toList (c.systemd.services.${name}.serviceConfig.BindReadOnlyPaths or [ ])
        ))
      )
      [
        "qbittorrent"
        "sonarr"
        "radarr"
      ];
    mkEvalCheck "silly-allowed-paths" sillyAllowedPathsNode;
  deluge-web =
    let
      c = delugeWebNode.config;
    in
    assert c.sops.secrets."deluge/proxy-htpasswd".owner == "nginx";
    assert
      c.services.nginx.virtualHosts."deluge.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    assert
      c.services.nginx.virtualHosts."sonarr-silly.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    assert
      c.services.nginx.virtualHosts."radarr-silly.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    assert !(c.sops.secrets ? "deluge/wg.conf");
    assert
      c.services.nginx.virtualHosts."prowlarr-silly.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    assert
      c.services.nginx.virtualHosts."transmission-silly.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    assert !(c.systemd.services ? transmission-silly);
    assert !(c.systemd.services ? qbittorrent-silly);
    assert
      c.services.nginx.virtualHosts."qbittorrent-silly.example.test".locations."/".basicAuthFile
      == "/run/secrets/deluge/proxy-htpasswd";
    mkEvalCheck "deluge-web" delugeWebNode;
  sonarr-silly-requires-deluge =
    assert lib.any (
      a: !a.assertion && lib.hasInfix "applications/sonarr-silly requires" a.message
    ) sonarrSillyWithoutDelugeNode.config.assertions;
    assert lib.any (
      a: !a.assertion && lib.hasInfix "applications/radarr-silly requires" a.message
    ) sonarrSillyWithoutDelugeNode.config.assertions;
    assert lib.any (
      a: !a.assertion && lib.hasInfix "applications/prowlarr-silly requires" a.message
    ) sonarrSillyWithoutDelugeNode.config.assertions;
    assert lib.any (
      a: !a.assertion && lib.hasInfix "applications/transmission-silly requires" a.message
    ) sonarrSillyWithoutDelugeNode.config.assertions;
    assert lib.any (
      a: !a.assertion && lib.hasInfix "applications/qbittorrent-silly requires" a.message
    ) sonarrSillyWithoutDelugeNode.config.assertions;
    checkPkgs.runCommand "sonarr-silly-requires-deluge" { } ''touch "$out"'';
  joal =
    let
      c = joalNode.config;
      joalUnit = c.systemd.services.joal;
    in
    assert assertSecret joalNode "joal/ui-path" ./tests/sops/joal.json "ui_path";
    assert assertSecret joalNode "joal/ui-secret" ./tests/sops/joal.json "ui_secret";
    assert builtins.elem "ui-path:/run/secrets/joal/ui-path" (
      lib.toList joalUnit.serviceConfig.LoadCredential
    );
    assert builtins.elem "ui-secret:/run/secrets/joal/ui-secret" (
      lib.toList joalUnit.serviceConfig.LoadCredential
    );
    # JOAL doit toujours rejoindre le netns VPN qBittorrent : aucun mode
    # réseau hôte/public ne doit être représentable par les options.
    assert joalUnit.serviceConfig.NetworkNamespacePath == "/run/netns/qbittorrent";
    assert builtins.elem "qbittorrent-netns.service" joalUnit.bindsTo;
    assert builtins.elem "/etc/netns/qbittorrent/resolv.conf:/etc/resolv.conf" (
      lib.toList joalUnit.serviceConfig.BindReadOnlyPaths
    );
    assert builtins.attrNames c.infra.joal == [
      "settings"
      "url"
      "webuiPort"
    ];
    assert c.infra.joal.settings.client == "qbittorrent-5.2.2.client";
    assert c.systemd.sockets.joal-webui.listenStreams == [ "10.100.0.1:8091" ];
    assert c.systemd.sockets.joal-ui-bootstrap.listenStreams == [ "10.100.0.1:8092" ];
    assert c.systemd.sockets.joal-ui-bootstrap.socketConfig.Accept;
    assert builtins.elem "ui-secret:/run/secrets/joal/ui-secret" (
      lib.toList c.systemd.services."joal-ui-bootstrap@".serviceConfig.LoadCredential
    );
    assert lib.any (
      rule: rule.port == 8091 && rule.allowedTags == [ "web-server" ]
    ) c.infra.security.acls;
    assert lib.any (
      rule: rule.port == 8092 && rule.allowedTags == [ "web-server" ]
    ) c.infra.security.acls;
    assert c.infra.ingress.joal.proxyTo == [ "http://10.100.0.1:8091" ];
    assert builtins.elem "/var/lib/joal" c.infra.backup.paths;
    mkEvalCheck "joal" joalNode;
  joal-requires-qbittorrent =
    assert lib.any (
      assertion:
      !assertion.assertion
      && lib.hasInfix "applications/joal exige applications/qbittorrent" assertion.message
    ) joalWithoutQbittorrentNode.config.assertions;
    checkPkgs.runCommand "joal-requires-qbittorrent" { } ''
      touch "$out"
    '';
  qbittorrent-sso =
    let
      c = qbittorrentSsoNode.config;
      oauth2 = c.services.kanidm.provision.systems.oauth2.oauth2-proxy;
      qbtVhost = c.services.nginx.virtualHosts."qbt.example.test";
      joalWebsocket = qbtVhost.locations."= /joal";
      joalBootstrap = qbtVhost.locations."= /joal/ui/bootstrap.js";
      joalWebui = qbtVhost.locations."/joal/";
    in
    # Un seul garde SSO par vhost : JOAL sous /joal hérite du groupe
    # qbittorrent_users au lieu de créer un auth handler concurrent.
    assert builtins.attrNames c.infra.oauth2Proxy.apps == [ "qbittorrent" ];
    assert c.infra.oauth2Proxy.apps.qbittorrent.group == "qbittorrent_users";
    assert builtins.hasAttr "qbittorrent_users" c.services.kanidm.provision.groups;
    assert oauth2.scopeMaps.qbittorrent_users == [
      "openid"
      "profile"
      "email"
    ];
    assert oauth2.claimMaps.sso_groups.valuesByGroup.qbittorrent_users == [ "qbittorrent_users" ];
    assert oauth2.basicSecretFile == "/run/secrets/sso/oauth2-proxy-client-secret";
    assert oauth2.originUrl == [ "https://auth.example.test/_ssoproxy/callback" ];
    assert c.services.oauth2-proxy.enable;
    assert
      c.services.oauth2-proxy.oidcIssuerUrl == "https://auth.example.test/oauth2/openid/oauth2-proxy";
    assert c.services.oauth2-proxy.cookie.domain == ".example.test";
    assert c.services.oauth2-proxy.extraConfig."proxy-prefix" == "/_ssoproxy";
    assert c.services.oauth2-proxy.extraConfig."oidc-groups-claim" == "sso_groups";
    assert lib.hasInfix "auth_request /_ssoproxy/auth" qbtVhost.extraConfig;
    assert joalWebsocket.proxyPass == "http://ig-joal-websocket";
    assert lib.all (
      location:
      !location.proxyWebsockets
      && lib.hasInfix "proxy_http_version 1.1;" location.extraConfig
      && lib.hasInfix "proxy_set_header Upgrade $http_upgrade;" location.extraConfig
      && lib.hasInfix "proxy_set_header Connection $ingress_connection;" location.extraConfig
    ) [ joalWebsocket joalWebui ];
    assert joalBootstrap.proxyPass == "http://ig-joal-bootstrap";
    assert joalWebui.proxyPass == "http://ig-joal-webui";
    assert lib.hasInfix "crossorigin=\"use-credentials\"" joalWebui.extraConfig;
    assert lib.hasInfix "bootstrap.js" joalWebui.extraConfig;
    assert lib.hasInfix "allowed_groups=qbittorrent_users"
      qbtVhost.locations."= /_ssoproxy/auth".proxyPass;
    assert
      qbtVhost.locations."@ssoLogin".return
      == "307 https://auth.example.test/_ssoproxy/start?rd=$scheme://$host$request_uri";
    assert
      c.services.nginx.virtualHosts."auth.example.test".locations."/_ssoproxy/".proxyPass
      == "http://127.0.0.1:4180";
    assert assertSecret qbittorrentSsoNode "sso/oauth2-proxy-client-secret"
      ./tests/sops/oauth2-proxy.json
      "oidc_client_secret";
    assert c.sops.secrets."sso/oauth2-proxy-client-secret".owner == "kanidm";
    assert assertSecret qbittorrentSsoNode "oauth2-proxy/cookie-secret" ./tests/sops/oauth2-proxy.json
      "cookie_secret";
    # SSO actif : bypass d'auth qBittorrent pour le subnet veth
    assert lib.hasInfix "AuthSubnetWhitelist=10.200.0.0/30" c.systemd.services.qbittorrent.preStart;
    mkEvalCheck "qbittorrent-sso" qbittorrentSsoNode;
  servarr =
    let
      c = servarrNode.config;
      radarrUnit = c.systemd.services.radarr;
      exporter = c.services.prometheus.exporters.exportarr-radarr;
      media = c.infra.servarr.mediaGroup;
      downloads = "/var/lib/qBittorrent/qBittorrent/downloads";
    in
    # Configuration imposée par variables d'environnement : c'est le seul
    # canal qui gagne sur le config.xml réécrit par l'application.
    assert radarrUnit.environment.RADARR__SERVER__BINDADDRESS == "10.100.0.1";
    assert radarrUnit.environment.RADARR__SERVER__PORT == "7878";
    assert radarrUnit.environment.RADARR__AUTH__METHOD == "External";
    assert c.systemd.services.sonarr.environment.SONARR__SERVER__PORT == "8989";
    assert c.systemd.services.sonarr.environment.SONARR__AUTH__METHOD == "External";
    assert assertSecret servarrNode "radarr/api-key" ./tests/sops/radarr.json "api_key";
    assert assertSecret servarrNode "sonarr/api-key" ./tests/sops/sonarr.json "api_key";
    assert lib.hasInfix "RADARR__AUTH__APIKEY" c.sops.templates."radarr.env".content;
    assert c.services.radarr.environmentFiles == [ c.sops.templates."radarr.env".path ];
    # Partage médiathèque et téléchargements
    assert media.enable;
    assert c.users.groups.media.gid == media.gid;
    assert builtins.elem "media" (lib.toList radarrUnit.serviceConfig.SupplementaryGroups);
    assert radarrUnit.serviceConfig.UMask == "0002";
    assert c.systemd.services.qbittorrent.serviceConfig.UMask == "0002";
    assert c.systemd.tmpfiles.settings.servarr.${downloads}.d.mode == "2775";
    assert c.systemd.tmpfiles.settings.servarr.${downloads}.d.group == "media";
    # L'exporteur local interroge l'application par la clé d'API, pas le SSO
    assert exporter.url == "http://10.100.0.1:7878";
    assert exporter.apiKeyFile == "/run/secrets/radarr/api-key";
    assert exporter.environment.INTERFACE == "10.100.0.1";
    assert lib.any (
      rule:
      rule.port == 7878 && rule.allowedTags == [ "web-server" ] && rule.allowedIps == [ "10.100.0.1" ]
    ) c.infra.security.acls;
    assert lib.any (
      rule: rule.port == 9709 && rule.allowedTags == [ "prometheus" ]
    ) c.infra.security.acls;
    assert (builtins.head c.infra.telemetry.radarr).targets == [ "test:9708" ];
    assert lib.any (
      job:
      job.job_name == "radarr"
      && job.static_configs == [
        {
          targets = [ "test:9708" ];
          labels.host = "test";
        }
      ]
    ) c.services.prometheus.scrapeConfigs;
    assert (builtins.head c.infra.telemetry.sonarr).targets == [ "test:9709" ];
    assert c.infra.ingress.radarr.proxyTo == [ "http://10.100.0.1:7878" ];
    assert builtins.elem ./nixos/modules/applications/dashboards/sonarr.json
      c.infra.grafana.dashboards;
    # SSO : un garde par application, donc un groupe Kanidm par application
    assert c.infra.oauth2Proxy.apps.radarr.group == "radarr_users";
    assert builtins.hasAttr "sonarr_users" c.services.kanidm.provision.groups;
    assert lib.hasInfix "allowed_groups=radarr_users"
      c.services.nginx.virtualHosts."radarr.example.test".locations."= /_ssoproxy/auth".proxyPass;
    # Sauvegarde : instantané SQLite cohérent dans le chemin sauvegardé
    assert builtins.elem "/var/lib/radarr" c.infra.backup.paths;
    assert lib.any (
      command:
      lib.hasInfix ".backup '$tmp'" command && lib.hasInfix "/var/lib/radarr/db-backup" command
    ) c.infra.backup.prepareCommands;
    mkEvalCheck "servarr" servarrNode;
  servarr-without-sso =
    let
      c = servarrWithoutSsoNode.config;
    in
    # Sans nœud kanidm, déléguer l'authentification au proxy ouvrirait
    # l'ingress : l'application garde son propre formulaire.
    assert c.systemd.services.radarr.environment.RADARR__AUTH__METHOD == "Forms";
    assert c.systemd.services.radarr.environment.RADARR__AUTH__REQUIRED == "Enabled";
    assert c.infra.oauth2Proxy.apps == { };
    assert lib.any (lib.hasInfix "aucun nœud kanidm") c.warnings;
    mkEvalCheck "servarr-without-sso" servarrWithoutSsoNode;
  template =
    assert builtins.isAttrs templateParsed;
    assert builtins.pathExists ./template/inventory/hardware/vps1/hardware.nix;
    mkEvalCheck "template" templateNode;
  sops-wireguard =
    assert assertSecret wireguardSopsNode "wireguard/private-key" ./tests/sops/wireguard/test.json
      "privateKey";
    assert
      wireguardSopsNode.config.networking.wireguard.interfaces.wg0.privateKeyFile
      == "/run/secrets/wireguard/private-key";
    mkEvalCheck "sops-wireguard" wireguardSopsNode;
  acme-claims =
    let
      c = acmeClaimsNode.config;
      kanidmCert = c.security.acme.certs."primary-kanidm-exact-auth-example-test";
      webCert = c.security.acme.certs."primary-nginx-wildcard-example-test";
      claimOut = c.infra.acme.claims.kanidm.certificate;
    in
    # claim exact : SAN unique, clé propre, redémarrage du consommateur
    assert kanidmCert.domain == "auth.example.test";
    assert kanidmCert.extraDomainNames == [ ];
    assert kanidmCert.group == "acme";
    assert kanidmCert.reloadServices == [ ];
    assert lib.hasInfix "try-restart kanidm.service" kanidmCert.postRun;
    assert kanidmCert.environmentFile == "/run/secrets/acme/issuers/primary/dns-credentials";
    # claims ingress : apex + enfant fusionnés dans un seul groupe wildcard
    assert webCert.domain == "example.test";
    assert webCert.extraDomainNames == [ "*.example.test" ];
    assert webCert.group == "nginx";
    assert webCert.reloadServices == [ "nginx.service" ];
    assert c.security.acme.acceptTerms;
    assert c.security.acme.maxConcurrentRenewals == 1;
    # sortie calculée du claim : chemins et unités stables
    assert claimOut.name == "primary-kanidm-exact-auth-example-test";
    assert claimOut.fullchain == "/var/lib/acme/primary-kanidm-exact-auth-example-test/fullchain.pem";
    assert claimOut.key == "/var/lib/acme/primary-kanidm-exact-auth-example-test/key.pem";
    assert claimOut.unit == "acme-primary-kanidm-exact-auth-example-test.service";
    # dépendances douces des consommateurs vers le bootstrap du certificat
    assert builtins.elem claimOut.unit c.systemd.services.kanidm.wants;
    assert builtins.elem claimOut.unit c.systemd.services.kanidm.after;
    assert builtins.elem "acme-primary-nginx-wildcard-example-test.service" c.systemd.services.nginx.wants;
    # plan calculé : deux groupes, claims rattachés
    assert builtins.attrNames c.infra.acme.plan == [
      "primary-kanidm-exact-auth-example-test"
      "primary-nginx-wildcard-example-test"
    ];
    assert
      lib.naturalSort c.infra.acme.plan."primary-nginx-wildcard-example-test".claims == [
        "ingress-gitea"
        "ingress-www"
      ];
    mkEvalCheck "acme-claims" acmeClaimsNode;
  acme-rejections =
    let
      messages = failedAssertions acmeRejectionsNode;
      hasError = infix: lib.any (lib.hasInfix infix) messages;
    in
    assert hasError "no ACME issuer matches 'nope.example.org'";
    assert hasError "an exact claim must declare exactly one name";
    assert hasError "ambiguous ACME issuers for 'dup.example.test'";
    checkPkgs.runCommand "acme-rejections" { } ''touch "$out"'';
  ingress-compiler =
    let
      c = ingressCompilerNode.config;
      appVhost = c.services.nginx.virtualHosts."app.example.test";
      secureVhost = c.services.nginx.virtualHosts."secure.example.test";
      bucketVhost = c.services.nginx.virtualHosts."*.s3.example.test";
    in
    # deux entrées sur le même hôte fusionnent en un vhost, routes distinctes
    assert appVhost.locations ? "/prefix/";
    assert appVhost.locations ? "/prefix/metrics";
    assert appVhost.locations ? "= /prefix/ws";
    assert appVhost.locations."/prefix/".proxyPass == "http://ig-app-main";
    assert appVhost.locations."/prefix/metrics".return == "403";
    # strip-prefix : slash final sur l'upstream
    assert appVhost.locations."= /prefix/ws".proxyPass == "http://ig-app-ws-ws/";
    assert
      builtins.attrNames c.services.nginx.upstreams."ig-app-ws-ws".servers == [
        "127.0.0.1:3000"
        "127.0.0.2:3000"
      ];
    assert appVhost.forceSSL;
    assert appVhost.useACMEHost == "primary-nginx-wildcard-example-test";
    assert lib.hasInfix "client_max_body_size 2G" appVhost.extraConfig;
    # backend https : schéma porté par proxyTo, proxy_ssl_verify off
    assert secureVhost.locations."/".proxyPass == "https://ig-secure-main";
    assert lib.hasInfix "proxy_ssl_verify off" secureVhost.locations."/".extraConfig;
    # wildcard : server_name regex limité à un label, capture disponible
    assert bucketVhost.serverName == "~^(?<infra_subdomain>[^.]+)\\.s3\\.example\\.test$";
    assert bucketVhost.useACMEHost == "primary-nginx-wildcard-s3-example-test";
    assert lib.hasInfix "X-Bucket $infra_subdomain" bucketVhost.locations."/".extraConfig;
    # hôte exact prioritaire : émetteur secondary, couverture exacte
    assert
      c.infra.acme.claims."ingress-special".certificate.name
      == "secondary-nginx-exact-special-example-test";
    assert
      c.services.nginx.virtualHosts."special.example.test".useACMEHost
      == "secondary-nginx-exact-special-example-test";
    # groupes émis localement pour les deux émetteurs
    assert c.security.acme.certs ? "primary-nginx-wildcard-example-test";
    assert c.security.acme.certs."primary-nginx-wildcard-example-test".group == "nginx";
    assert c.security.acme.certs."secondary-nginx-exact-special-example-test".dnsProvider == "cloudflare";
    mkEvalCheck "ingress-compiler" ingressCompilerNode;
  ingress-rejections =
    let
      messages = failedAssertions ingressRejectionsNode;
      hasError = infix: lib.any (lib.hasInfix infix) messages;
    in
    assert hasError "url must be HTTPS";
    assert hasError "duplicate route for 'dup.example.test /'";
    assert hasError "conflicts with endpoint.host 'b.example.test'";
    assert hasError "backends mix http and https schemes";
    assert hasError "proxyPass is owned by the compiler";
    assert hasError "route needs proxyTo or a nginx fragment";
    assert hasError "invalid path '/../etc'";
    checkPkgs.runCommand "ingress-rejections" { } ''touch "$out"'';
  sops-acme =
    assert assertSecret acmeClaimsNode "acme/issuers/primary/dns-credentials" ./tests/sops/acme.json
      "issuers/primary/dnsCredentials";
    assert acmeClaimsNode.config.sops.secrets."acme/issuers/primary/dns-credentials".owner == "acme";
    assert acmeClaimsNode.config.sops.secrets."acme/issuers/primary/dns-credentials".group == "acme";
    # un nœud sans claim local ne déchiffre aucun secret ACME
    assert
      lib.filterAttrs (n: _: lib.hasPrefix "acme/" n) wireguardSopsNode.config.sops.secrets == { };
    mkEvalCheck "sops-acme" acmeClaimsNode;
  sops-grafana =
    assert assertSecret grafanaSopsNode "grafana/password" ./tests/sops/grafana.json "password";
    assert assertSecret grafanaSopsNode "grafana/secret" ./tests/sops/grafana.json "grafana_secret";
    assert assertSecret grafanaSopsNode "sso/grafana-client-secret" ./tests/sops/grafana.json
      "oidc_client_secret";
    assert grafanaSopsNode.config.sops.secrets."sso/grafana-client-secret".owner == "kanidm";
    mkEvalCheck "sops-grafana" grafanaSopsNode;
  sops-jellyfin =
    assert assertSecret stableServicesNode "jellyfin/jellarr-api-key" ./tests/sops/jellyfin.json
      "jellarr_api_key";
    assert stableServicesNode.config.sops.secrets."jellyfin/jellarr-api-key".mode == "0400";
    assert stableServicesNode.config.sops.templates."jellarr.env".owner == "jellarr";
    assert stableServicesNode.config.sops.templates."jellarr.env".group == "jellarr";
    mkEvalCheck "sops-jellyfin" stableServicesNode;
  sops-kanidm =
    assert assertSecret grafanaSopsNode "kanidm/idm-admin-password" ./tests/sops/kanidm.json
      "idm_admin_password";
    assert grafanaSopsNode.config.sops.secrets."kanidm/idm-admin-password".owner == "kanidm";
    assert grafanaSopsNode.config.sops.secrets."kanidm/idm-admin-password".mode == "0400";
    mkEvalCheck "sops-kanidm" grafanaSopsNode;
  sops-docker-registry =
    assert assertSecret registrySopsNode "docker-registry/accounts" ./tests/sops/docker-registry.json
      "accounts";
    mkEvalCheck "sops-docker-registry" registrySopsNode;
  sops-restic =
    assert assertSecret resticSopsNode "restic/repository" ./tests/sops/restic.json "repository";
    assert assertSecret resticSopsNode "restic/password" ./tests/sops/restic.json "password";
    assert assertSecret resticSopsNode "restic/env" ./tests/sops/restic.json "env";
    mkEvalCheck "sops-restic" resticSopsNode;
  sops-rclone =
    assert assertSecret rcloneSopsNode "rclone/test" ./tests/sops/rclone-sync.json "test";
    assert rcloneSopsNode.config.infra.rcloneSync.mounts.test.configFile == null;
    assert lib.hasInfix "/run/secrets/rclone/test"
      rcloneSopsNode.config.systemd.services.rclone-config-test.script;
    mkEvalCheck "sops-rclone" rcloneSopsNode;
  template-config-boundary =
    checkPkgs.runCommand "template-config-boundary"
      {
        nativeBuildInputs = [ checkPkgs.ripgrep ];
      }
      ''
        if rg -n '(sops\.|sopsFile|deployment\.keys|/run/secrets|builtins\.readFile|dnsCredentials[[:space:]]*=|accounts[[:space:]]*=|password(File)?[[:space:]]*=|grafanaSecret(File)?[[:space:]]*=|repository(File)?[[:space:]]*=|env(File)?[[:space:]]*=|config(Content|File)[[:space:]]*=)' ${./template/config}; then
          echo 'template/config must contain only functional infra.* choices' >&2
          exit 1
        fi
        touch "$out"
      '';
  infect-parser = checkPkgs.runCommand "infect-parser" { nativeBuildInputs = [ checkPkgs.bash ]; } ''
    bash ${./scripts}/test-infect.sh
    touch "$out"
  '';
  sops-script =
    checkPkgs.runCommand "sops-script"
      {
        nativeBuildInputs = [
          checkPkgs.bash
          checkPkgs.coreutils
          checkPkgs.gnugrep
          checkPkgs.gnused
          checkPkgs.jq
          checkPkgs.ripgrep
          checkPkgs.apacheHttpd
          checkPkgs.openssl
        ];
      }
      ''
        ROOT=${./.} bash ${./scripts}/test-sops-project.sh
        touch "$out"
      '';
  script-packages = checkPkgs.symlinkJoin {
    name = "script-packages";
    paths = lib.attrValues (builtins.removeAttrs self.packages.x86_64-linux [ "default" ]);
  };
}
