# Aura — diario de migraña

App nativa para iPhone (SwiftUI, iOS 17+) para registrar migrañas, ver patrones y llevar un informe al médico.
Uso personal. Sin cuentas ni servidores: los datos viven en tu iPhone y en tu iCloud privado.

## Qué hace

- **Registro en 8 pasos**: hora de inicio/fin, intensidad (escala de 10 puntos o 3 niveles), mapa de la cabeza
  (delante/detrás), síntomas, desencadenantes, medicamentos con su efecto, métodos de alivio y nota.
- **Resumen**: migraña en curso o días sin dolor, registro del día (medicación o nota sin migraña), semana, mes y presión.
- **Calendario** por gravedad con marca de medicación, detalle por día y lista de todas las migrañas.
- **Informes** (30 días, 90 días, todo o personalizado): frecuencia, gravedad, hora de comienzo, duración,
  días de la semana, localización, eficacia de medicamentos, síntomas, desencadenantes, alivio y notas.
  Exporta a **PDF** para el médico.
- **Presión atmosférica** (Open-Meteo, gratis y sin clave): valor actual, tendencia, pronóstico de 7 días,
  días con cambios fuertes y tu sensibilidad a la presión según tus migrañas.
- **Cuestionario MIDAS** con historial.
- **Apple Salud**: cada migraña terminada se guarda como «Dolor de cabeza» con su gravedad; también importa.
- **iCloud**: sincronización automática (SwiftData + CloudKit) y copia manual en JSON.

## Estructura

```
Aura.xcodeproj         proyecto (Xcode 16+, carpetas sincronizadas: todo lo de Aura/ se compila solo)
Aura/App               arranque, pestañas, tema y formatos
Aura/Models            modelos SwiftData, catálogos y mapa de la cabeza
Aura/Services          estadísticas, presión, Apple Salud, copias y PDF
Aura/Views             pantallas
Config/                Info.plist y entitlements (HealthKit, iCloud, Push)
scripts/asc_signing.py firma para TestFlight con la API de App Store Connect
.github/workflows      compilación en Macs de GitHub
```

## Compilar sin Mac (GitHub Actions)

- **Compilar (sin firma)** — se ejecuta en cada push. Comprueba que todo compile y deja un `.ipa` sin firmar
  en *Actions → la ejecución → Artifacts*. Sirve para Sideloadly, pero así **iCloud y Apple Salud no funcionan**
  (Sideloadly quita esos permisos).
- **Subir a TestFlight** — se ejecuta en cada push a `main` (o a mano). Firma con tu cuenta de desarrollador
  y sube a TestFlight. Es la forma de tener iCloud y Salud.

### Configuración (una vez)

1. Secretos del repositorio (*Settings → Secrets and variables → Actions*), los mismos que en Lentes IA:
   `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`.
2. Opcional, variable `IOS_BUNDLE_ID` (por defecto `cl.aura.diario`).
3. Ejecuta *Subir a TestFlight*. El script crea el identificador y activa HealthKit, iCloud y Push solo.
   Si falta algo, el registro de la ejecución dice exactamente qué hacer en el navegador:
   - **App en App Store Connect**: *Apps → + → Nueva app*, iOS, ID de paquete `cl.aura.diario`.
   - **Contenedor de iCloud**: en developer.apple.com, *Identifiers → iCloud Containers → +*
     `iCloud.cl.aura.diario`, y luego en el identificador `cl.aura.diario` → iCloud → *Configure* → márcalo.
4. Instala desde la app TestFlight del iPhone.

### iCloud: Development y Production

CloudKit tiene dos entornos. Las compilaciones usan **Development** por defecto (variable `CLOUDKIT_ENV`),
porque ahí la app crea sola la estructura de datos. Cuando todo funcione:

1. En [CloudKit Console](https://icloud.developer.apple.com) → contenedor → *Deploy Schema Changes* a Production.
2. En la app: *Perfil → Exportar copia (JSON)* (los datos de un entorno no pasan al otro).
3. Crea la variable `CLOUDKIT_ENV` = `Production` y vuelve a subir.
4. Con la nueva versión: *Perfil → Importar copia*.

## Privacidad

- No hay servidores propios ni analítica. La única conexión externa es Open-Meteo, que recibe
  solo coordenadas aproximadas para la presión.
- Nunca subas claves (`.p8`, `.p12`, perfiles) al repositorio: van en los secretos de GitHub.

## Aviso

Aura es una herramienta de registro personal: no diagnostica ni reemplaza a un profesional de la salud.
Datos meteorológicos: [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0).
