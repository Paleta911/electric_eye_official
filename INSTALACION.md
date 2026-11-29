# Instalación de Electric Eye (Windows 11)

Esta guía instala el frontend, backend y módulo de IA en una máquina Windows 11 de 64 bits. La cámara IP y las fotos para reconocimiento facial son opcionales; se configuran después.

Para ver de qué trata el proyecto, consulta [README.md](README.md). Para contribuir, consulta [CONTRIBUTING.md](CONTRIBUTING.md).

## Requisitos

Instala estos componentes antes de ejecutar el instalador del proyecto:

1. **Git** para descargar el repositorio.
2. **Node.js 22.22.3 x64**, la versión registrada en [`.nvmrc`](.nvmrc). Incluye npm. Esta versión está dentro de las compatibles con Angular 21 ([tabla oficial](https://angular.dev/reference/versions)).
3. **Python 3.13 x64** mediante el [Python Install Manager oficial para Windows](https://www.python.org/downloads/windows/) o el instalador de 64 bits de [Python 3.13.17](https://www.python.org/downloads/release/python-31317/). Con el Install Manager, abre una terminal nueva y ejecuta `py install 3.13`. Después, `py -3.13 --version` debe responder `Python 3.13.x`. Si tienes el launcher clásico `py.exe` y no reconoce `py install`, instala Python 3.13.17 con el instalador tradicional o reemplaza el launcher por el Install Manager.
4. **CMake 3.17 o posterior** y **Visual Studio Build Tools** con la carga “Desarrollo para escritorio con C++” y un Windows SDK. `dlib`, usado por el reconocimiento facial, se compila durante la instalación.
5. **MongoDB Community Server** instalado como servicio de Windows. Selecciona “Install MongoD as a Service” en el instalador; el servicio normalmente inicia al terminar la instalación.

Enlaces oficiales: [Node.js](https://nodejs.org/en/download/), [Python](https://www.python.org/downloads/windows/), [CMake](https://cmake.org/download/), [Visual Studio Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/), [MongoDB Community para Windows](https://www.mongodb.com/docs/manual/tutorial/install-mongodb-on-windows/).

> El procedimiento automatizado documentado aquí está soportado en Windows 11 x64. No se ha validado en macOS, Linux, Windows ARM ni máquinas sin permisos para instalar los requisitos previos.

## Descargar e instalar

Abre PowerShell y ejecuta:

```powershell
git clone https://github.com/Paleta911/electric_eye_official.git
cd electric_eye_official
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

El script:

- verifica las versiones y herramientas de compilación requeridas;
- crea `.env` si no existe y genera secretos locales para JWT e ingesta de IA;
- crea el entorno virtual `.venv` e instala las dependencias Python con versiones fijadas;
- instala exactamente las dependencias de Node registradas en ambos archivos `package-lock.json`.

La instalación de PyTorch y la compilación de `dlib` pueden tardar varios minutos y requieren una conexión a internet. El script no sobrescribe un `.env` válido existente. El archivo `.env` queda fuera de Git.

### Iniciar MongoDB

Comprueba en PowerShell:

```powershell
Get-Service MongoDB
Test-NetConnection 127.0.0.1 -Port 27017
```

El servicio debe estar en estado `Running` y el puerto debe aceptar conexiones. Si está detenido, abre `services.msc`, busca **MongoDB** y pulsa **Iniciar**. También puedes ejecutar `Start-Service MongoDB` desde una terminal con permisos administrativos.

La plantilla usa `mongodb://localhost:27017` para desarrollo local. Si usarás MongoDB Atlas u otro servidor, cambia `MONGO_URI` en `.env` por la cadena de conexión correspondiente.

## Ejecutar el sistema

Abre una terminal de PowerShell por componente desde la carpeta raíz `electric_eye_official` y deja cada una abierta.

### Backend

```powershell
Set-Location .\backend
npm start
```

Comprueba el estado desde otra terminal:

```powershell
Invoke-RestMethod http://127.0.0.1:3000/health
```

Debe mostrar `status: ok` y `database: true`.

### Frontend

```powershell
Set-Location .\frontend
npm start
```

Abre [http://localhost:4200](http://localhost:4200).

### Crear el primer usuario

No hay credenciales de demo ni base de datos precargada en GitHub. Cada instalación crea sus propios usuarios y datos.

1. Registra una cuenta en el sitio.
2. Desde otra terminal, genera una clave de activación:

   ```powershell
   Set-Location .\backend
   npm run create-activation-key
   ```

3. Copia la clave que aparece en la terminal y actívala desde el sitio. La clave es de un solo uso.
4. Si necesitas que esa cuenta sea administradora, después de activarla ejecuta:

   ```powershell
   npm run promote-admin -- correo@ejemplo.com
   ```

### Módulo de IA

Desde la raíz del repositorio:

```powershell
.\.venv\Scripts\python.exe .\Main.py
```

Elige cámara de PC o configura `CAMERA_IP_URL` en `.env` para una cámara IP. Para registrar detecciones en el backend, `AI_INGEST_KEY` ya queda configurada por `setup.ps1`.

## Archivos de cámara, fotos y entrenamiento

- El modelo de inferencia YOLO `entrenamiento.pt` sí está incluido en el repositorio.
- No se incluyen fotos de personas ni `reference_encodings.pkl`. Para reconocimiento facial, crea una carpeta por persona dentro de `fotos` y coloca allí imágenes propias con autorización para usarlas. La aplicación genera las codificaciones al ejecutar la IA.
- `dataset.rar` no está incluido. No es necesario para ejecutar el modelo incluido; se requiere un dataset propio si se desea entrenar otro modelo.
- Para snapshots de cámara IP, configura `CAMERA_RTSP_URL` en `.env`. Mantén usuario y contraseña solo en `.env`, nunca en código, capturas o commits.

## Comprobaciones y solución de problemas

### El backend no conecta a MongoDB

Confirma que el servicio MongoDB esté en `Running`, que el puerto `27017` esté disponible y que `MONGO_URI` en `.env` corresponda al servidor activo. Después, reinicia `npm start`.

### La instalación de Python falla al compilar `dlib`

Confirma que estás usando Python x64 3.13, que `cmake --version` funciona y que Visual Studio Installer muestra la carga “Desarrollo para escritorio con C++” con MSVC x64 y Windows SDK. Cierra y vuelve a abrir PowerShell tras instalar esas herramientas.

### La IA no reconoce rostros

Confirma que `fotos` contiene subcarpetas con imágenes válidas de las personas. Si cambias las imágenes después de generar `reference_encodings.pkl`, elimina ese archivo y vuelve a iniciar la IA para regenerarlo.

### Validar cambios del proyecto

Frontend:

```powershell
cd electric_eye_official\frontend
npm run build
npm test -- --watch=false --browsers=ChromeHeadless --reporters=progress
```

Backend:

```powershell
cd electric_eye_official\backend
npm test
npm audit --omit=dev
```

## Detener servicios

Presiona `Ctrl+C` en las terminales del frontend, backend e IA. MongoDB corre como servicio de Windows y se puede dejar activo para próximos usos.

## Licencia

Electric Eye se distribuye bajo la [GNU Affero General Public License v3.0 únicamente](LICENSE) (`AGPL-3.0-only`).
