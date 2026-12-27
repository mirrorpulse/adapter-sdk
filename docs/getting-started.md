# Getting started

[简体中文](zh-CN/getting-started.md) · [العربية](ar-SA/getting-started.md) · [Français](fr-FR/getting-started.md) · [Русский](ru-RU/getting-started.md) · [Español](es-ES/getting-started.md)

Build the template first so you have a known working package. Then replace its
in-memory backend one operation at a time and try the resulting Worker in
MirrorPulse.

## Prerequisites

- PowerShell 7 and the .NET SDK selected in the template's `global.json`.
- A Windows x64 or ARM64 machine to run a matching Worker. The shell launcher
  on macOS or Linux can cross-build both Windows payloads.
- A disposable MirrorPulse setup and a storage fixture you control for Host
  and provider tests.

## 1. Build the template

Create a repository from the [Adapter template](https://github.com/mirrorpulse/adapter-template)
and clone your new repository. Run `Build-Adapter.cmd` on Windows or
`./build-adapter.sh` on Linux or macOS. From PowerShell, you can specify a
development version.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

The launcher prints the path of the `.mpadapter` below `artifacts/release`.
It builds the same package for both Windows architectures and uses a
disposable test key. Only a Host configured to trust that signer can install it.
The signed package and its companion signature should stay together.

## Read and write a real test file

Clone into a short empty directory. If publishing reports MSB3030 for runtimeconfig.json, retry from a short checkout with the pinned SDK. Use PowerShell 7 and GitHub CLI on Windows. Sign in with gh auth login for the public test runner. After the first build, run this in the template root with exactly one package.

```powershell
$packages = @(Get-ChildItem artifacts/release -Recurse -Filter '*.mpadapter')
if ($packages.Count -ne 1) { throw 'Use a clean checkout with one package' }
$package = $packages[0].FullName
$key = [Security.Cryptography.RSA]::Create()
try {
    $key.ImportFromPem([IO.File]::ReadAllText("$package.public.pem"))
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($key.ExportSubjectPublicKeyInfo()))
} finally { $key.Dispose() }
Get-FileHash -LiteralPath $package -Algorithm SHA256 | Select-Object -ExpandProperty Hash
pwsh ./eng/verify-template-worker.ps1 -PackagePath $package
```

Compare the first digest with the build's DER SubjectPublicKeyInfo fingerprint through a separate trusted channel. The second identifies the entire package. Stop on any mismatch. A disposable key changes on each build. The expected signer for this exercise is MirrorPulse Dry Run. Repeat the Worker test on both architectures with the same signed bytes.

Open readme.txt in a disposable deployment. Read the first six bytes (Memory), edit a copy, save it, reopen it and compare the bytes. Try renaming and deleting that copy. Use a second deployment to check isolation. The sample forgets changes on exit. Keep real data elsewhere.

Follow the request from Program.cs into MemoryWorker.cs. Break in ListAsync and ReadAsync, then BeginUploadAsync and ReceiveChunkAsync. Limit files to 2 MiB and the source to 8 MiB. MutateAsync handles moves and deletes. Test a stale revision and cancel a transfer. For persistent storage commit the operation ID, request fingerprint and resulting revision with the change. Read the receipt on retry. Reject a changed request and report uncertainty when evidence is missing.

[MemoryWorker.cs](https://github.com/mirrorpulse/adapter-sdk/blob/develop/samples/MirrorPulse.Adapter.SampleWorker/MemoryWorker.cs) · [Local](https://github.com/mirrorpulse/adapter-local) · [Worker v2](https://github.com/mirrorpulse/adapter-sdk/blob/develop/spec/worker-v2.md)

## 2. Give the package its own identity and settings

| File in the template | What to change |
| --- | --- |
| `eng/release-manifest.json` | Set the canonical Adapter ID, publisher, root key, and protocol and package metadata. Keep the Adapter ID and root key stable after publication. |
| `template/package/forms/config.xml` | Declare the per-deployment connection settings the Host collects and mark them required or optional. |
| `template/package/locales/en-US.json` | Define the English title, description, field labels, option labels and image text. |
| `template/package/assets/logo.png` | Supply your own local logo and update the manifest path if it changes. |
| `samples/MirrorPulse.Adapter.SampleWorker/` | Replace the sample’s in-memory storage implementation. Retain the SDK-based process and frame handling. |

Start with a plain endpoint field and a password field if the backend requires
credentials. Add localized help explaining the expected endpoint format. The
Host presents the form and stores its values, including credentials. Read
normal settings and opaque credential references when the Host starts the Worker.
See [Package configuration](package-configuration.md) for complete examples.

## 3. Add the first storage operations

Use a small fixture you control. Implement listing and stat first. Follow with
a bounded range read so MirrorPulse can read the content of a listed file. Return
the selected root key on every operation, keep directory cursors scoped to
their directory, and surface a revision mismatch as a conflict. With writes
enabled, exercise retries using the original operation ID and verify what
happens after the connection or Worker stops. Follow
[Implement a Worker](implementing-a-worker.md) for the message sequence.

## 4. Try a signed package in MirrorPulse

1. Choose Settings → Install Adapter. Select the package and its .public.pem file. Verify the ID, publisher, signer, purpose and fingerprint before explicitly granting trust. Confirm installation separately. Reject unsigned builds. Use the CLI below only for an already trusted signer. Run
   `mp adapter install --package 'C:\path\to\your-adapter.mpadapter'` from a
   standard edition that trusts your test signer. Use your edition's CLI alias
   when building a custom edition.
2. Create a deployment for the installed version. Enter the required form
   values, save them, then enable the deployment if it is disabled.
3. Verify that the Host starts the Worker and the root shows only the
   configured fixture. Read a small file through MirrorPulse and compare the
   bytes with the source.
4. If the Adapter supports writes, verify one change through MirrorPulse and
   check the backend. Stop and reopen the Host. The deployment should keep
   its configuration, and reconnecting should preserve its scope.

Verify the actual published package separately from source or test-key
packages. See [Test and publish an Adapter](test-and-publish.md).

## Run the SDK sample independently

If you cloned the SDK repository, run the following from its root. Its
in-memory Worker and contract executable demonstrate the process protocol.

```powershell
dotnet restore MirrorPulse.Adapter.sln --locked-mode
dotnet build MirrorPulse.Adapter.sln -c Release --no-restore
dotnet run --project tests/MirrorPulse.Adapter.ContractTests -c Release --no-build
```

Use a stable signing identity for distribution. Keep the PFX inputs in protected CI. Publish the package, signature, public key and checksum. Announce the fingerprint separately. Install a higher version side by side, switch one deployment and verify reads and writes before migrating the rest. On failure pause it and return to the last compatible trusted version. Never replace published bytes.

`MIRRORPULSE_ADAPTER_SIGNING_PFX_BASE64` · `MIRRORPULSE_ADAPTER_SIGNING_PFX_PASSWORD` · `pwsh ./Build-Adapter.ps1 -Version 1.0.0 -ReleaseSignature`
