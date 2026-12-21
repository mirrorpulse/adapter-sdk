# Cómo crear un adaptador

Un adaptador conecta un origen de almacenamiento con MirrorPulse. Compila y comprueba primero el paquete de ejemplo de la plantilla y sustituye después el almacenamiento en memoria paso a paso. Cada paquete declara una raíz y admite varias implementaciones independientes.

## Requisitos

Instala PowerShell 7 y el SDK de .NET indicado en `global.json` de la plantilla. Usa Windows 11 x64 o ARM64 para ejecutar el proceso de la arquitectura correspondiente. Puedes compilar los paquetes de Windows desde macOS o Linux. Prepara un entorno de prueba de MirrorPulse separado y un origen de almacenamiento que controles.

## Compilar el paquete de ejemplo

Crea un repositorio a partir de la [plantilla de adaptador](https://github.com/mirrorpulse/adapter-template) y clónalo. Ejecuta `Build-Adapter.cmd` en Windows o `./build-adapter.sh` en macOS o Linux. También puedes ejecutar este comando desde la raíz del repositorio.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

El script crea un paquete `.mpadapter` para x64 y ARM64 en `artifacts/release` y lo firma con una clave de desarrollo desechable. Conserva juntos el paquete y el archivo de firma. Usa un entorno de prueba configurado para confiar en ese publicador.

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

1. Vuelve a compilar el paquete e instálalo desde la gestión de adaptadores de MirrorPulse. En una edición estándar que confíe en el publicador de prueba también puedes ejecutar el siguiente comando.

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. Crea una implementación de la versión instalada. Rellena los campos obligatorios, guárdalos y activa la implementación si es necesario.
3. Comprueba que el proceso se conecta y que la carpeta solo muestra el origen configurado. Abre un archivo pequeño y compara su contenido.
4. Si se admite la escritura, edita un archivo de prueba y comprueba el cambio en el origen. Detén y vuelve a abrir el host, y comprueba la configuración y el ámbito de la raíz.

Antes de publicar, sigue [Probar y publicar un adaptador](../test-and-publish.md) para verificar el paquete firmado real en ambas arquitecturas de Windows. Los nombres de la API y los campos de máquina se mantienen en inglés.
