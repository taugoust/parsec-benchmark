{ pkgs }:
let
  lib = pkgs.lib;
  # Both mirrors were fetched independently and match the SHA-256 published at
  # https://github.com/dupeiran001/cxl-shm-bench/blob/
  # de554b11bdc692bdd7da97e726b415368c48a304/parsec/setup.sh
  archive = pkgs.fetchurl {
    urls = [
      ("https://github.com/cirosantilli/parsec-benchmark/releases/download/3.0/"
        + "parsec-3.0-input-sim.tar.gz")
      "https://zenodo.org/records/21314344/files/parsec-3.0-input-sim.tar.gz?download=1"
    ];
    hash = "sha256-N4s2U9hZfK0pR2sg/1IL2yW46QJpo/BE4mL/ZgiZ/tI=";
  };
  archiveSha256 = "a1700a08a043ae6e94f02e5f159b8f999051809bc42830fc6614d94b3a75d9bb";
  model = "Face_Data/Eftychis_840k";
  front = "${model}/Front_370k";
  muscles = [
    "buccinator" "corrugator_supercilii" "depressor_anguli_oris"
    "depressor_labii_inferioris" "levator_anguli_oris" "levator_labii_superioris"
    "llsan_lateral" "llsan_medial" "mentalis" "nasalis_alar" "orbicularis_oculi"
    "procerus" "risorius" "zygomatic_major" "zygomatic_minor"
  ];
  partitions = [ "1" "2" "3" "4" "6" "8" "16" "32" "64" "128" ];
  files = map (name: "${front}/${name}") [
    "attachment_list.txt" "face_simulation.tet" "face_simulation_original.log"
    "jaw_joint_parameters" "muscle_list.txt" "peak_isometric_stress_list.txt"
    "nasalis_transverse.constitutive_data" "orbicularis_oris.constitutive_data"
  ] ++ lib.concatMap (muscle: map (side:
    "${front}/${muscle}_${side}.constitutive_data") [ "left" "right" ]) muscles
    ++ map (part: "${front}/${part}.attached_nodes") [
      "cranium" "cranium_extended" "flesh" "flesh_extended" "jaw"
    ] ++ lib.concatMap (partition: [
      "${front}/face_simulation_${partition}.tet"
      "${front}/node_divisions_${partition}.dat"
      "${front}/particle_positions_${partition}.dat"
    ]) partitions
    ++ lib.concatMap (part: lib.concatMap (smooth: map (ext:
      "${model}/eftychis_${part}_collision_surface${smooth}.${ext}")
      [ "phi" "rgd" "tri" ]) [ "" "_smoothed" ]) [ "cranium" "jaw" ]
    ++ map (frame: "Face_Data/Motion_Data/Storytelling_Controls/storytelling_controls.${frame}")
      [ "1" "2" ];
  data = pkgs.runCommand "parsec-input-data-facesim" {
    nativeBuildInputs = [ pkgs.gnutar pkgs.gzip pkgs.coreutils ];
  } ''
    tar -xOzf ${archive} \
      parsec-3.0/pkgs/apps/facesim/inputs/input_simsmall.tar > input_simsmall.tar
    echo '${archiveSha256}  input_simsmall.tar' | sha256sum -c -
    mkdir -p "$out/simsmall"
    tar -xf input_simsmall.tar -C "$out/simsmall"
  '';
in { inherit archive archiveSha256 files data; }
