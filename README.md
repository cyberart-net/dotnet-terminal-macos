# DotNetTerminal

Swift package for running terminal tools and routing NDJSON messages (macOS).

## Install (SwiftPM)

```swift
.package(url: "https://github.com/cyberart-net/dotnet-terminal-macos.git", from: "0.1.0")
```

## Use

```swift
import DotNetTerminal

let terminal = TerminalClient(
    bundledId: "MyTool",
    bundledNameArm64: "MyTool_arm64",
    bundledNameX64: "MyTool_x64"
)
```

