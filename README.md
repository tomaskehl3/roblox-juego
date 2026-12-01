# 🎣 AquaGranja — Juego de Pesca + Granja de Peces (Roblox / Rojo)

Base jugable en **Luau + Rojo** para un juego de Roblox que combina **pesca con minijuego de barra**, **granja propia con estanques 3D** que generan monedas pasivas y un **sistema mixto de efectos y bonificaciones** (pasivos al colocar peces en estanques + boosts temporales al consumirlos).

---

## ✨ Qué incluye esta versión inicial (MVP Jugable)

- **Mapa autogenerado listo para probar**: Isla principal, lago, Muelle de Pesca con faroles, Tienda de Cañas, Mercado y 6 Parcelas de Granja (cada jugador recibe la suya al entrar).
- **Pesca con minijuego de barra/timing**:
  - Caña 3D equipada como `Tool` (también podés usar el botón **🎣 Lanzar Caña**).
  - Boya y tanza visual sobre el lago.
  - Barra interactiva compatible con **Mouse, Espacio y Pantalla táctil**, cuya dificultad y velocidad dependen de la rareza del pez.
- **12 especies de peces en 6 rarezas** (`Común`, `Poco Común`, `Raro`, `Épico`, `Legendario`, `Mítico`), con variación de **peso** y probabilidad de variante **✨ Brillante (Shiny)**.
- **Sistema mixto de bonificaciones**:
  - **Pasivas (Estanques)**: Colocá peces en tus estanques para verlos nadar en 3D, generar monedas por segundo y sumar buffs permanentes (`Suerte`, `Monedas`, `Ingreso Granja`, `Vel. Pesca`, `Barra Minijuego`, `Vel. Movimiento`, `Peso`).
  - **Consumibles (Boosts temporales)**: Consumí peces desde el inventario para activar potenciadores con temporizador visible en el HUD.
- **Progresión y tienda**:
  - 5 cañas progresivas (desde *Caña de Bambú* hasta *Caña Abisal Mítica*).
  - Desbloqueo de hasta 6 estanques por granja.
  - Venta individual o venta rápida de peces Comunes/Poco Comunes (conservando Brillantes).
  - Bestiario de especies descubiertas y guardado en `DataStoreService` (con respaldo automático en memoria cuando probás en Studio sin API activada).

---

## 🚀 Cómo probarlo en Roblox Studio con Rojo

### Opción A — Sincronización en vivo (Recomendada)

1. Instalá **Rojo** en tu PC (por ejemplo con [Rokit](https://github.com/rojo-rbx/rokit): `rokit install`, o descargando el ejecutable desde [rojo.space](https://rojo.space/docs/v7/getting-started/installation/)).
2. Instalá el plugin oficial de **Rojo** en Roblox Studio.
3. En la carpeta de este repositorio, corré:
   ```bash
   rojo serve
   ```
4. Abrí un lugar nuevo (*Baseplate*) en **Roblox Studio**, abrí el plugin de Rojo y tocá **Connect**.
5. Presioná **Play (F5)** ¡y listo! El mapa, la caña, tu granja y toda la UI se crean automáticamente.

### Opción B — Generar un archivo `.rbxl` directo

```bash
rojo build -o AquaGranja.rbxl
```
Luego abrí `AquaGranja.rbxl` con doble click en Roblox Studio y presioná **Play (F5)**.

---

## 📁 Estructura del Proyecto

```text
├── default.project.json          # Configuración de Rojo
├── rokit.toml                    # Versión fijada de Rojo
└── src/
    ├── ReplicatedStorage/Shared/
    │   ├── Config/
    │   │   ├── GameConfig.luau   # Rarezas, probabilidades, precios de estanques
    │   │   ├── FishDatabase.luau # Catálogo de 12 peces, buffs pasivos y consumibles
    │   │   └── RodDatabase.luau  # Catálogo de 5 cañas de pescar
    │   └── Remotes.luau          # RemoteEvents y RemoteFunctions centralizados
    ├── ServerScriptService/Server/
    │   ├── init.server.luau      # Arranque del servidor y ciclo de jugadores
    │   ├── WorldBuilder.luau     # Generador del mapa inicial y peces 3D
    │   ├── DataService.luau      # DataStore + leaderstats
    │   ├── BuffService.luau      # Cálculo en tiempo real de todas las bonificaciones
    │   ├── FarmService.luau      # Parcelas, estanques, nado 3D y cobro de monedas
    │   ├── FishingService.luau   # Cañas, lanzamiento, suerte y validación de capturas
    │   └── ShopService.luau      # Compra de cañas, venta y consumo de peces
    └── StarterPlayer/StarterPlayerScripts/Client/
        ├── init.client.luau      # Arranque del cliente y conexión de herramientas
        ├── FishingMinigame.luau  # Minijuego de barra/timing
        ├── HudController.luau    # HUD, notificaciones, Inventario, Granja, Tienda, Bestiario
        └── UIHelpers.luau        # Tema visual y componentes UI reutilizables
```

---

## 🛠️ Cómo personalizar y expandir el juego

- **Agregar nuevos peces**: Editá `src/ReplicatedStorage/Shared/Config/FishDatabase.luau` y agregá una nueva entrada a `SpeciesList` con sus `PassiveBuffs` y `Consumable`.
- **Agregar nuevas cañas**: Editá `src/ReplicatedStorage/Shared/Config/RodDatabase.luau`.
- **Reemplazar el mapa por tu propio diseño 3D en Studio**: Si creás manualmente una carpeta `AquaGranjaWorld` en `Workspace` (manteniendo `FishingLake` y `FarmPlots`), `WorldBuilder` la detectará y la usará en lugar de construir la versión inicial.
