# Cómo crear un adaptador

[English](../getting-started.md) · [中文](../zh-CN/getting-started.md) · [Français](../fr-FR/getting-started.md) · [Español](../es-ES/getting-started.md) · [Русский](../ru-RU/getting-started.md) · [العربية](../ar-SA/getting-started.md)

Un adaptador conecta un origen de almacenamiento con MirrorPulse. Compila y comprueba primero el paquete de ejemplo de la plantilla y sustituye después el almacenamiento en memoria paso a paso. Cada paquete declara una raíz y admite varias implementaciones independientes.

## Requisitos

Instala PowerShell 7 y el SDK de .NET indicado en `global.json` de la plantilla. Usa Windows 11 x64 o ARM64 para ejecutar el proceso de la arquitectura correspondiente. Puedes compilar los paquetes de Windows desde macOS o Linux. Prepara un entorno de prueba de MirrorPulse separado y un origen de almacenamiento que controles.

## Compilar el paquete de ejemplo

Crea un repositorio a partir de la [plantilla de adaptador](https://github.com/mirrorpulse/adapter-template) y clónalo. Ejecuta `Build-Adapter.cmd` en Windows o `./build-adapter.sh` en macOS o Linux. También puedes ejecutar este comando desde la raíz del repositorio.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

El script crea un paquete `.mpadapter` para x64 y ARM64 en `artifacts/release` y lo firma con una clave de desarrollo desechable. Conserva juntos el paquete y el archivo de firma. Usa un entorno de prueba configurado para confiar en ese publicador.

## Leer y escribir un archivo de prueba

Clona en una carpeta vacía de ruta corta. Si aparece MSB3030 para runtimeconfig.json, vuelve a intentarlo en una ruta corta con el SDK fijado. Instala PowerShell 7 y GitHub CLI en Windows. Usa gh auth login para obtener el ejecutor público. Tras la primera compilación, ejecuta este bloque en la raíz de la plantilla con un solo paquete.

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

Compara el primer hash con la huella DER SubjectPublicKeyInfo del proceso de compilación mediante un canal independiente de confianza. El segundo identifica el paquete completo. Detente si difieren. La clave temporal cambia en cada compilación. El firmante esperado es MirrorPulse Dry Run. Prueba los mismos bytes firmados en ambas arquitecturas.

Abre readme.txt en una implementación desechable. Lee los seis primeros bytes (Memory), edita una copia, guarda, vuelve a abrir y compara los bytes. Cambia el nombre y elimina la copia. Comprueba el aislamiento con otra implementación. Los cambios se pierden al salir. Guarda los datos reales aparte.

Sigue la solicitud desde Program.cs hasta MemoryWorker.cs. Pon puntos de interrupción en ListAsync y ReadAsync y después en BeginUploadAsync y ReceiveChunkAsync. Límites de 2 MiB por archivo y 8 MiB por origen. MutateAsync gestiona movimientos y eliminaciones. Prueba una revisión obsoleta y una cancelación. En almacenamiento persistente guarda el cambio junto al ID, huella de solicitud y revisión final. Lee el recibo al reintentar. Rechaza solicitudes modificadas y señala resultados inciertos.

[MemoryWorker.cs](https://github.com/mirrorpulse/adapter-sdk/blob/develop/samples/MirrorPulse.Adapter.SampleWorker/MemoryWorker.cs) · [Local](https://github.com/mirrorpulse/adapter-local) · [Worker v2](https://github.com/mirrorpulse/adapter-sdk/blob/develop/spec/worker-v2.md)

## Configurar la identidad del paquete y los campos de conexión

- `eng/release-manifest.json`. Define un identificador único del adaptador, el publicador, la clave de la raíz y el intervalo del protocolo. Tras publicar, conserva el identificador y la clave.
- `template/package/forms/config.xml`. Declara los campos de conexión de cada implementación e indica cuáles son obligatorios.
- `template/package/locales/`. Traduce el título, la descripción, los campos, las opciones y el texto alternativo de las imágenes. Mantén las mismas claves en todos los idiomas.
- `template/package/assets/logo.png`. Añade un logotipo local. Si cambia de ubicación, actualiza la ruta en el manifiesto.
- `samples/MirrorPulse.Adapter.SampleWorker/`. Sustituye el almacenamiento en memoria y conserva la gestión de procesos y mensajes que proporciona el SDK.

Consulta [Configuración del paquete](../package-configuration.md) para ver ejemplos de formularios, traducciones y autorización. El host de MirrorPulse muestra el formulario y guarda los resultados de la autorización. El proceso del adaptador recibe la configuración necesaria y referencias opacas a las credenciales.

## Probar lectura, escritura y recuperación

Empieza por listar directorios, consultar metadatos y leer un intervalo limitado de un archivo. Usa la clave de raíz de la solicitud y limita cada cursor a su directorio. Informa de un conflicto si la versión no cumple la condición de escritura. Si se admite la escritura, prueba un reintento y un reinicio del proceso con el mismo identificador de operación. Consulta [Implementar un Worker](../implementing-a-worker.md).

## Instalar y ejecutar una implementación

1. En Configuración → Instalar Adapter elige el paquete y su archivo .public.pem. Comprueba ID, editor, firmante, propósito y huella antes de autorizarlo. Confirma la instalación por separado. Rechaza paquetes sin firma. Usa el siguiente comando solo para firmantes de confianza.

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. Crea una implementación de la versión instalada. Rellena los campos obligatorios, guárdalos y activa la implementación si es necesario.
3. Comprueba que el proceso se conecta y que la carpeta solo muestra el origen configurado. Abre un archivo pequeño y compara su contenido.
4. Si se admite la escritura, edita un archivo de prueba y comprueba el cambio en el origen. Detén y vuelve a abrir el host, y comprueba la configuración y el ámbito de la raíz.

Antes de publicar, sigue [Probar y publicar un adaptador](../test-and-publish.md) para verificar el paquete firmado real en ambas arquitecturas de Windows. Los nombres de la API y los campos de máquina se mantienen en inglés.

## Comprueba la sesión del Worker

Al arrancar, lee los argumentos con `AdapterWorkerProcessArguments`, conéctate mediante `AdapterNamedPipeClient` y limita `AdapterControlChannel` a la instancia y la sesión actuales. Envía Hello y conserva el identificador de la solicitud. Al recibir el Ready correspondiente, ejecuta `AdapterHandshake.ValidateReady` antes de seleccionar el protocolo. Usa solo las capacidades acordadas. Lee la raíz y la configuración autorizadas y envía Connected cuando la conexión esté lista. No conectes al almacenamiento si la raíz está desactivada.

Usa un único lector de tramas y escribe las tramas completas en orden. Mientras se carga un archivo, sigue aceptando la orden de cancelación correspondiente. Al terminar, cierra los flujos y libera los recursos temporales. Evita incluir credenciales o errores originales del servidor en respuestas y registros habituales.

## Prueba y publicación

Ejecuta la comprobación siguiente en el repositorio creado desde la plantilla. Crea dos despliegues con un origen de prueba y verifica el aislamiento de la configuración y del estado. Prueba la paginación y la lectura por rangos. El Worker debe rechazar revisiones antiguas, raíces incorrectas y cursores no válidos. Si admite escritura, prueba una carga interrumpida y una respuesta perdida. Comprueba el ID original y la liberación de recursos al cancelar. Indica de forma explícita si no puedes confirmar el resultado.

```powershell
pwsh ./eng/verify.ps1
```

El paquete declara una raíz e incluye los Workers de `win-x64` y `win-arm64`, los recursos locales y los avisos obligatorios. Usa el firmante y la política de confianza previstos para verificar el mismo paquete firmado en ambas arquitecturas. Registra el commit de origen, el SHA-256 del paquete y el resultado observado. Mantén las claves de raíz y campos y los identificadores publicados. Si cambian los archivos del paquete, publica una versión nueva.

Usa una identidad estable y protege las entradas PFX en la CI. Publica paquete, firma, clave pública y suma de comprobación. Anuncia la huella aparte. Instala una versión superior en paralelo y cambia una implementación. Comprueba lecturas y escrituras antes de migrar el resto. Si falla, pausa y vuelve a la última versión compatible de confianza. Nunca sustituyas los bytes publicados.

`MIRRORPULSE_ADAPTER_SIGNING_PFX_BASE64` · `MIRRORPULSE_ADAPTER_SIGNING_PFX_PASSWORD` · `pwsh ./Build-Adapter.ps1 -Version 1.0.0 -ReleaseSignature`

## SDK · Windows

```powershell
git clone -b develop https://github.com/mirrorpulse/adapter-sdk.git C:\SDK
Set-Location C:\SDK
dotnet restore MirrorPulse.Adapter.sln --locked-mode
dotnet build MirrorPulse.Adapter.sln -c Release --no-restore
dotnet run --project tests/MirrorPulse.Adapter.ContractTests -c Release --no-build
```

`Actual memory Worker process conformance passed.`
