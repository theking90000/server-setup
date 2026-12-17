{ config, lib, pkgs, services, ... }:
let
  cfg = config.infra.vm;
  node = config.infra.nodes.${config.infra.nodeName};
  keys = map lib.trim config.users.users.root.openssh.authorizedKeys.keys;
  disk = "/var/lib/libvirt/images/${cfg.name}.qcow2";
  image = pkgs.fetchurl {
    url = "https://cloud.debian.org/images/cloud/trixie/20261217-2695/debian-13-generic-arm64-20261217-2695.qcow2";
    sha512 = "659b0c994ed75fc74aeeb1b199b25c584caac2128726546343165e9b5bf5598f838cd6ed72c0a8114498722b796bb5cb3b39fce2a7c435f7f431b3ba03b10a9d";
  };

  userData = pkgs.writeText "user-data" ("#cloud-config\n" + builtins.toJSON {
    disable_root = false;
    ssh_pwauth = false;
    users = [
      {
        name = "root";
        lock_passwd = true;
        ssh_authorized_keys = keys;
      }
    ];
  });
  metaData = pkgs.writeText "meta-data" (builtins.toJSON {
    instance-id = cfg.name;
    local-hostname = cfg.name;
  });
  seed = pkgs.runCommand "nocloud.iso" { nativeBuildInputs = [ pkgs.xorriso ]; } ''
    xorriso -as mkisofs -o "$out" -V cidata -J -r -graft-points \
      user-data=${userData} meta-data=${metaData}
  '';

  domain = pkgs.writeText "debian-vm.xml" ''
    <domain type="kvm">
      <name>${cfg.name}</name>
      <memory unit="MiB">${toString cfg.memoryMiB}</memory>
      <vcpu>${toString cfg.vcpus}</vcpu>
      <os firmware="efi">
        <type arch="aarch64" machine="virt">hvm</type>
        <boot dev="hd"/>
      </os>
      <features><acpi/><gic version="host"/></features>
      <cpu mode="host-passthrough"/>
      <devices>
        <disk type="file" device="disk">
          <driver name="qemu" type="qcow2" discard="unmap"/>
          <source file="${disk}"/>
          <target dev="vda" bus="virtio"/>
        </disk>
        <disk type="file" device="disk">
          <driver name="qemu" type="raw"/>
          <source file="${seed}"/>
          <target dev="vdb" bus="virtio"/>
          <readonly/>
        </disk>
        <interface type="direct">
          <mac address="${toString cfg.macAddress}"/>
          <source dev="${lib.escapeXML node.publicInterface}" mode="bridge"/>
          <model type="virtio"/>
        </interface>
        <console type="pty"><target type="serial" port="0"/></console>
        <rng model="virtio"><backend model="random">/dev/urandom</backend></rng>
      </devices>
    </domain>
  '';
in
{
  options.infra.vm = {
    name = lib.mkOption {
      type = lib.types.strMatching "[a-z][a-z0-9-]{0,62}";
      default = "debian";
      description = "Nom du domaine libvirt et du disque persistant.";
    };
    memoryMiB = lib.mkOption {
      type = lib.types.ints.positive;
      default = 4096;
      description = "Mémoire de la VM en Mio.";
    };
    vcpus = lib.mkOption {
      type = lib.types.ints.positive;
      default = 2;
      description = "Nombre de processeurs virtuels.";
    };
    diskSizeGiB = lib.mkOption {
      type = lib.types.ints.positive;
      default = 32;
      description = "Taille initiale en Gio, appliquée uniquement à la création du disque.";
    };
    macAddress = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}");
      default = null;
      description = "Adresse MAC unique sur le LAN pour le bail DHCP.";
    };
    zramPercent = lib.mkOption {
      type = lib.types.ints.between 0 100;
      default = 0;
      description = "Capacité du swap zram de l'hôte en pourcentage de RAM (0 pour ne pas le gérer).";
    };
  };

  config = lib.mkMerge [
    { infra.registeredTags = [ "vm" ]; }
    (lib.mkIf (services.hasTag "vm") {
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isAarch64;
          message = "Le tag vm nécessite un hôte ARM64 avec KVM.";
        }
        {
          assertion = cfg.macAddress != null && keys != [ ];
          message = "Le tag vm nécessite infra.vm.macAddress et une clé SSH autorisée pour root.";
        }
      ];

      zramSwap = lib.mkIf (cfg.zramPercent > 0) {
        enable = true;
        algorithm = "zstd";
        memoryPercent = cfg.zramPercent;
      };
      boot.kernelModules = [ "macvtap" "vhost_net" ];
      networking.dhcpcd.denyInterfaces = [ "macvtap*" ];
      virtualisation.libvirtd = {
        enable = true;
        qemu.runAsRoot = false;
        onBoot = "ignore";
        onShutdown = "shutdown";
      };

      # systemd assure le démarrage. Une redéfinition laisse la VM active intacte.
      systemd.services.debian-vm = {
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" "libvirt-guests.service" ];
        after = [ "network-online.target" "libvirtd.service" "libvirt-guests.service" ];
        requires = [ "libvirtd.service" ];
        path = [ pkgs.libvirt pkgs.gnused config.virtualisation.libvirtd.qemu.package ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
        };
        script = ''
          set -euo pipefail
          disk=${disk}
          install -d -m 0710 -g qemu-libvirtd "$(dirname "$disk")"
          if [[ ! -e "$disk" ]]; then
            tmp=$(mktemp "$disk.XXXXXX")
            trap 'rm -f "$tmp"' EXIT
            cp --reflink=auto ${image} "$tmp"
            chmod 600 "$tmp"
            qemu-img resize -f qcow2 "$tmp" ${toString cfg.diskSizeGiB}G
            chown qemu-libvirtd:qemu-libvirtd "$tmp"
            mv "$tmp" "$disk"
          fi
          export LIBVIRT_DEFAULT_URI=qemu:///system
          # Sans UUID, libvirt interprète chaque définition comme un nouveau domaine.
          if uuid=$(virsh domuuid ${cfg.name} 2>/dev/null); then
            sed "/<name>/a <uuid>$uuid</uuid>" ${domain} | virsh define /dev/stdin
          else
            virsh define ${domain}
          fi
          active=$(virsh list --name)
          if ! grep -Fxq '${cfg.name}' <<< "$active"; then
            virsh start ${cfg.name}
          fi
        '';
      };
    })
  ];
}
