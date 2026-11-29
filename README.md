# OpenSwiftProject Toolchain Example

This repository is a self-contained smoke test for the current OpenSwiftProject Swift 6.3 + GNUstep Objective-C interop toolchain work.

It builds a tiny Objective-C GNUstep module, imports it from Swift with
`-enable-objc-interop -objc-runtime-vendor=gnustep`, and runs the result inside a
Docker toolchain image. This revision requires GNUstep class-symbol/selector
lowering and imported-class runtime metadata support. It supplies no per-class
ELF linker aliases, selector-registration shim, or runtime metadata shim.

## Quick Start

This revision requires the **unreleased runtime-metadata toolchain** (Linux
ARM64). Use a locally built candidate containing the compiler and runtime
changes for [swift#2](https://github.com/OpenSwiftProject/swift/issues/2):

```sh
git clone https://github.com/OpenSwiftProject/toolchain-example.git
cd toolchain-example
./scripts/run-demokit.sh \
  --image openswift/runtime-metadata:test
```

The published `6.3-alpha.3` image does **not** contain this metadata support.
Its [release workflow](https://github.com/OpenSwiftProject/toolchain-docker/actions/runs/34049285226)
validated the older example at `1b449e25988e2b330ba21f287c4f83dc01ea13d7`,
which still used `ObjCInteropShim.c`. Use that revision for an alpha.3 run;
do not mix the new shim-free package with the old image.

The runner still defaults to the moving alpha alias below and only pulls
missing images. Until a metadata-enabled release is published, pass the local
candidate image explicitly. Rebuild all GNUstep client code after upgrading:
the compiler and runtime now agree on imported-reference enum layouts, including
nested Optionals; older GNUstep client objects are not ABI-compatible.

```text
ghcr.io/openswiftproject/swift-gnustep-toolchain:6.3-alpha-ubuntu24-aarch64
```

If GHCR is slow from your network, you can rewrite the default image through a GHCR-compatible mirror host:

```sh
./scripts/run-demokit.sh --ghcr-mirror <ghcr_mirror>
```

The same setting is available as an environment variable: `OPEN_SWIFT_GHCR_MIRROR=<ghcr_mirror>`.

For example, users in mainland China may try: `ghcr.nju.edu.cn`.

Expected output:

```text
ObjCGreeter: Hello from GNUstep Objective-C (4 items)
Swift saw class: ObjCGreeter
Swift saw class: NSString
Swift saw class: NSObject
Swift saw: Hello from GNUstep Objective-C
Swift saw item count: 4
Swift verified GNUstep selectors
Swift verified GNUstep metadata and lifetime
```

## Swift Package Build, Run, and Test

`Package.swift` expresses the demo as the same two-target shape used by a
normal Darwin package:

- `GNUstepObjCDemo`, a Swift executable target
- `ObjCDemoKit`, an Objective-C/Clang target used by the executable

It also includes `GNUstepObjCDemoTests`, a Swift integration-test target. Its
XCTest and Swift Testing cases each launch the built demo and assert the real
Objective-C/Foundation output. The target intentionally does not directly
depend on `ObjCDemoKit`: SwiftPM's generated test-discovery targets do not yet
inherit the target-scoped GNUstep Objective-C importer flags.

Run SwiftPM inside the metadata-enabled candidate. From the repository root:

```sh
docker run --rm --platform linux/arm64 \
  --mount "type=bind,src=$PWD,dst=/workspace/toolchain-example" \
  --workdir /workspace/toolchain-example \
  openswift/runtime-metadata:test \
  bash -c 'swift build && swift run GNUstepObjCDemo && swift test'
```

This writes SwiftPM build products to the checkout's ignored `.build` directory.
For both Debug and Release, run these commands inside the container:

```sh
swift build
swift run GNUstepObjCDemo
swift test
swift build --configuration release
swift run --configuration release GNUstepObjCDemo
swift test --configuration release
```

The published SwiftPM-enabled toolchain installs
`swift-package`, `swift-build`, `swift-run`, `swift-test`, LLBuild, IndexStore,
XCTest, Swift Testing, and SwiftPM's manifest runtime. This package has been
available since the earlier SwiftPM milestone; alpha.3 validation applies to
the historical example revision above. This shim-free revision additionally
requires the new metadata runtime and matching imported-reference layout in the
frontend. The manual runner is not a compatibility fallback for older images.

Local validation on **2026-10-07** passed clean Debug and Release
`swift build`/`swift run`/`swift test` (XCTest and Swift Testing), plus the manual
shared-library runner. The local candidate used a newly source-built compiler
and `libswiftCore` with existing SwiftPM/Foundation companions. Full-source CI
and a metadata-enabled toolchain release remain delivery gates.

## Run With Local Artifacts

If you have a locally built Swift toolchain and GNUstep prefix, point the example at those artifacts:

```sh
./scripts/run-demokit.sh \
  --local-artifacts \
  --toolchain /Volumes/Workspace/OpenSwiftProject/swift-toolchain-root/usr \
  --prefix /Volumes/Workspace/OpenSwiftProject/prefix \
  --base-image gnustep-bootstrap-ubuntu24
```

The local-artifacts mode mounts those paths into the container at:

```text
/opt/openswift/swift-6.3-gnustep/usr
/opt/openswift/gnustep
```

## Build The Toolchain Image Locally

The toolchain Docker build lives in a separate repository:

```text
OpenSwiftProject/toolchain-docker
```

Primary GHCR image names:

```text
ghcr.io/openswiftproject/swift-gnustep-toolchain:6.3-alpha-ubuntu24-aarch64
ghcr.io/openswiftproject/swift-gnustep-toolchain:6.3-alpha
```

This example can build or refresh the image from that repository before running:

```sh
./scripts/run-demokit.sh \
  --build-image \
  --toolchain-docker-repo https://github.com/OpenSwiftProject/toolchain-docker.git
```

You can override the image name:

```sh
OPEN_SWIFT_TOOLCHAIN_IMAGE=ghcr.io/openswiftproject/swift-gnustep-toolchain:6.3-alpha \
  ./scripts/run-demokit.sh
```

## What The Demo Covers

The Objective-C side uses:

- `NSObject`
- `NSString`
- `NSArray`
- `NSLog`
- ARC
- Blocks

The Swift side imports the Objective-C module and calls Objective-C methods:

```swift
import ObjCDemoKit

guard let greeter = ObjCGreeter() else {
  fatalError("ObjCGreeter allocation failed")
}
greeter.logFoundationObjects()

if let message = greeter.messageCString() {
  print("Swift saw:", String(cString: message))
}
print("Swift saw item count:", greeter.itemCount())
```

It also passes `ObjCGreeter.self`, `NSString.self`, and `NSObject.self` to an
Objective-C helper and verifies the class names. This exercises class references
to both the package's Objective-C target and the shared GNUstep Foundation
library. The metadata checks separately cover `Any` casts (including failure),
generic containers, nested Optional size/stride and values, type-name lookup,
superclass lookup, and final release of an Objective-C lifetime probe. Both
runners allocate `ObjCGreeter()` directly from Swift.

## Current Alpha Limitations

`DemoKit/ObjCInteropShim.c` is removed. Imported classes now use uniqued Swift
metadata wrappers and Objective-C retain/release value witnesses in
`libswiftCore`; the runtime preserves the native Linux Swift class ABI. This
addresses the imported-class scope of
[OpenSwiftProject/swift#2](https://github.com/OpenSwiftProject/swift/issues/2),
not complete Darwin-equivalent interoperability.

Per-class `--defsym` aliases are no longer used. The GNUstep frontend mode loads
the `._OBJC_REF_CLASS_*` slots exported by Clang's GNUstep ABI v2 providers.

`DarwinSelectorRefs.c` is also removed. The compiler emits writable GNUstep
selector records in `__objc_selectors`, registered by the Clang-generated image
initializer. Class/instance messages, property getters/setters, multi-argument
selectors, and repeated selectors in separate Swift source files are exercised.
Both workaround removals shipped in `6.3-alpha.3` under
[OpenSwiftProject/swift#3](https://github.com/OpenSwiftProject/swift/issues/3);
they are no longer pending demo-side fixes.

Source-level `#selector` also requires the Swift `ObjectiveC` module/overlay,
which this Linux toolchain does not yet install. Native selector literal IR is
covered separately; this example does not claim the complete Darwin Selector API.
Track the platform/overlay gap in
[OpenSwiftProject/swift#1](https://github.com/OpenSwiftProject/swift/issues/1).

The factory-isolation gate and unused `MakeObjCGreeter()` helper are removed.
Swift-defined classes within GNUstep-interoperating compilation units (including
`@objc` classes/subclasses), protocol metadata/conformances, weak/unowned
references, Foundation bridging, and general tagged-object transport through
native Linux `AnyObject`/bridge-object generic layouts remain follow-ups under
[swift#2](https://github.com/OpenSwiftProject/swift/issues/2) and
[swift#3](https://github.com/OpenSwiftProject/swift/issues/3). Objective-C ivars
are not exposed as Swift reflection fields. Runtime coverage remains Linux
ARM64; IR-only coverage of other targets is not runtime validation.

Directly importing `ObjCDemoKit` from a SwiftPM test target is also not yet a
supported claim. The current integration tests exercise the real executable
boundary while generated test-target importer settings and the remaining
runtime interop gaps are tracked separately.
See [the package-workflow tracker](https://github.com/OpenSwiftProject/toolchain-docker/issues/2)
and [the remaining example workarounds](https://github.com/OpenSwiftProject/toolchain-example/issues/1).

## Scripts

```text
scripts/run-demokit.sh
scripts/build-demokit-in-container.sh
scripts/prepare-toolchain-image.sh
```
