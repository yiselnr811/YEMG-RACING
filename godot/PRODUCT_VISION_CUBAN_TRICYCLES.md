# YEMG RACING — visión del producto: triciclos y bicitaxis cubanos

## Dirección del producto
YEMG RACING evoluciona hacia un juego 3D de conducción y competición centrado en vehículos cubanos de tres ruedas: bicitaxis y triciclos de pasajeros. Los coches y motos del prototipo actual no representan el producto final; deben considerarse contenido provisional hasta completar la conversión.

## Dirección visual 3D semirrealista (requisito obligatorio)
- El juego debe mantener una estética 3D semirrealista coherente en vehículos, escenarios, iluminación e interfaz; evitar el aspecto de bloques de prototipo, caricatura infantil o low-poly extremo.
- Modelos con proporciones creíbles y siluetas propias de bicitaxis cubanos: bastidor tubular, soldaduras y uniones sugeridas, guardabarros, llantas con neumático y rin, asiento tapizado, techo de lona o fibra, manillar, luces, frenos y tren motriz reconocible.
- Materiales PBR moderados: pintura automotriz con barniz, metal, goma, plástico, vidrio y textiles; imperfecciones sutiles, sin exagerar reflejos ni saturación.
- Iluminación natural, sombras suaves, oclusión ambiental y reflejos controlados. Priorizar compatibilidad con Godot Mobile/GL Compatibility y rendimiento estable en teléfonos Android.
- La cámara del garaje debe permitir inspeccionar el vehículo en 360 grados con escala y perspectiva consistentes. Los detalles deben seguir siendo legibles en pantallas pequeñas.
- La geometría de bloques solo se acepta como placeholder temporal y nunca como acabado visual final. Los modelos finales deben ser mallas 3D trabajadas, con piezas separadas para personalización.

## Modelos de referencia obligatorios
El catálogo inicial debe representar estos cuatro modelos concretos de las referencias visuales compartidas:

1. **Bicitaxi clásico (vehículo inicial):** estructura de bicicleta, una rueda delantera de dirección, dos ruedas traseras, pedales, puesto del conductor, asiento/plataforma trasera para pasajeros y techo sostenido por tubos.
2. **Mototriciclo cubano:** morro y cabina frontal reconocibles, motor de combustión, parabrisas/ventanas, carrocería cerrada o semi-cerrada y espacio de pasajeros.
3. **Triciclo eléctrico solar:** carrocería trasera para pasajeros, motor eléctrico, batería identificable y panel solar visible sobre el techo. El panel aporta una mejora de eficiencia/autonomía equilibrada; nunca energía ilimitada.
4. **Ecotaxi:** vehículo eléctrico urbano de colores llamativos, techo, frontal compacto y laterales abiertos o semiabiertos para pasajeros.

Cada modelo debe tener malla, silueta, proporciones, cabina/carrocería, tren motriz y parámetros físicos propios. No se acepta cambiar solamente el nombre o el color de un mismo triciclo. El bicitaxi clásico es el único disponible al inicio; el resto se desbloquea mediante progresión del juego, sin pagos reales.

## Secciones principales
- **Garaje:** catálogo y selección; vista 3D giratoria; colores, carrocerías, accesorios y personalización.
- **Motor:** potencia, aceleración, velocidad máxima y transmisión, según el tipo de propulsión.
- **Energía:** baterías, autonomía, motores eléctricos y paneles solares. Los paneles deben tener una función de juego coherente y equilibrada, no generar energía ilimitada.
- **Suspensión:** amortiguadores, estabilidad, frenos y neumáticos.
- **Estética:** luces LED, pintura, banderas cubanas, bocinas, techos y asientos.
- **Competición:** carreras individuales contra IA, campeonatos y contrarreloj.
- **Circuitos cubanos:** pistas originales inspiradas en entornos cubanos (calles, avenidas, malecón, carreteras y poblados), sin presentar escenarios ficticios como reproducciones exactas.

## Piezas y progresión
Las piezas intercambiables deben modificar la geometría visible del vehículo y, cuando corresponda, sus parámetros físicos. Las mejoras de motor, batería, suspensión, frenos y neumáticos deben ser compatibles con la categoría y el modelo. La interfaz debe mostrar compatibilidad, coste, efecto y requisitos antes de confirmar una compra.

## Mejoras y personalización obligatorias
Los cuatro modelos deben admitir mejoras persistentes y compatibles con su diseño. Las mejoras deben tener coste YRT, mostrar el efecto antes de confirmar y reflejarse tanto en la geometría visible como en el comportamiento.

- **Motor/transmisión:** pedalier, relación de transmisión y asistencia para el bicitaxi; motor y transmisión para el mototriciclo; motor/controlador para eléctricos.
- **Energía:** batería de mayor capacidad y panel solar más eficiente en el triciclo solar; batería/autonomía para el ecotaxi. No instalar paneles solares ficticios en modelos que no los incorporan.
- **Suspensión y frenos:** amortiguadores, horquilla, frenos y estabilidad; compatibilidad por modelo.
- **Ruedas/neumáticos:** neumáticos, rines y agarre con cambios visibles y efecto físico.
- **Carrocería y estética:** techo/lona, asientos, guardabarros, defensas, pintura, luces y accesorios propios de cada modelo.

Cada mejora debe tener nivel, precio, requisito y efecto cuantificado. Guardar localmente las piezas instaladas y el nivel de cada vehículo. Evitar que una mejora de velocidad destruya el equilibrio de frenado, estabilidad o autonomía. Las compras deben ser atómicas: no descontar YRT si no se puede instalar/guardar la mejora.
## Física por categoría
- **Pedales:** aceleración dependiente del pedaleo, relación de transmisión, fatiga o cadencia si se incorpora un sistema de esfuerzo.
- **Asistencia eléctrica:** pedaleo más asistencia limitada por potencia, batería y temperatura si se modela.
- **Combustión:** curva de par/potencia, marchas y respuesta del motor.
- **Eléctrico:** par instantáneo, entrega de potencia, consumo y autonomía.
- **Artesanales/adaptados:** configuración definida por cada modelo; no asumir que todos comparten las mismas prestaciones.

Todas las categorías deben tener manejo accesible en móvil, pero conservar diferencias perceptibles en aceleración, frenado, estabilidad, tracción y velocidad.

## Modos y conectividad
- Offline: carrera contra IA, conducción libre y contrarreloj.
- Guardado local: vehículos desbloqueados, piezas, configuraciones, saldo virtual y récords.
- Multijugador: conservar salas por Wi-Fi local y acceso mediante QR. El QR debe facilitar la conexión; no sustituye la validación de la sesión ni garantiza que la red local permita conectarse.

## Economía YRT
YRT permanece como moneda virtual local, ganada jugando y gastada en desbloqueos y mejoras. No debe exigir pagos reales para progresar. La billetera local actual es manipulable desde el dispositivo y solo sirve para progresión offline; no debe respaldar premios canjeables, transferencias ni competiciones con dinero.

## Orden de implementación
1. **Fundación y conversión:** definir arquitectura de datos por categoría, retirar la dependencia de coches/motos como vehículos finales y crear un primer bicitaxi jugable.
2. **Garaje y guardado:** catálogo de vehículos, vista giratoria, selección y persistencia local.
3. **Física diferenciada:** implementar y ajustar pedales, asistencia eléctrica, combustión y eléctrico con pruebas comparativas.
4. **Piezas y mejoras:** sistema de compatibilidad, piezas visibles y efectos físicos reales; conectar gastos YRT con identificadores idempotentes.
5. **Contenido:** circuitos cubanos, IA, conducción libre, contrarreloj, campeonatos y recompensas verificadas por eventos de carrera.
6. **Multijugador LAN:** conservar y estabilizar host/unión por Wi-Fi, QR y sincronización de vehículos.
7. **Validación Android:** pruebas de rendimiento, controles táctiles, persistencia, desconexiones y compilación mediante GitHub Actions.

## Criterios de aceptación
- Cada categoría posee al menos un modelo 3D identificable y una configuración física propia.
- Las piezas instaladas se ven en el vehículo y sus mejoras afectan el comportamiento.
- El garaje permite inspeccionar y rotar el vehículo sin iniciar una carrera.
- El progreso local sobrevive al cierre y reinicio de la aplicación.
- Los tres modos offline funcionan sin conexión.
- YRT se obtiene por eventos de juego reales, no por tiempo de aplicación ni por abrir menús.
- Las salas LAN conservan el flujo QR y muestran errores de conexión comprensibles.
- No declarar una función terminada hasta validar el proyecto Godot y el APK en dispositivo.
