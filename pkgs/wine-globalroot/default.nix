{ wineWow64Packages }:

wineWow64Packages.stagingFull.overrideAttrs (previousAttrs: {
  pname = "${previousAttrs.pname}-globalroot";

  # Some anti-tamper loaders reopen their own image through \\.\GLOBALROOT, which
  # Wine's ntdll rejects because it does not strip \??\GLOBALROOT\ or \GLOBAL??\.
  patches = (previousAttrs.patches or [ ]) ++ [
    ./globalroot.patch
  ];
})
