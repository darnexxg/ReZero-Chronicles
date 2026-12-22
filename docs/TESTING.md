# Verificación técnica

## Renderizado y plataforma

- Motor fijado en Godot 4.3.
- Renderizador Compatibility (OpenGL), perfil conservador para equipos con GPU integrada como Radeon Vega 7.
- La exportación de CI produce un ejecutable Windows Desktop x86_64 con el paquete de recursos integrado.
- El smoke test usa Xvfb y Mesa por software para ejecutar el renderizador real `gl_compatibility`; no usa el renderer dummy de `--headless`.
- CI fuerza el controlador de audio `Dummy` porque el runner no dispone de dispositivo ALSA/PulseAudio. Esto evita confundir la ausencia de hardware de audio en Linux CI con un fallo del juego.
- El aviso de V-Sync no soportado por Xvfb/Mesa se excluye de la comprobación estricta; los errores del motor, errores de scripts y demás advertencias siguen haciendo fallar el smoke test.

## Persistencia de progreso

El estado se escribe primero en `user://chronicles.save.tmp`. Antes de sustituir el archivo principal se valida que el diccionario tenga los campos esperados, tipos correctos, ruta reconocida e índice de objetivo dentro del rango. La copia anterior se conserva como `.bak` y la carga intenta recuperar desde la copia si el archivo principal está dañado.

## Pruebas automatizadas

`tests/checkpoint_test.gd` verifica:

1. Escritura y lectura de un checkpoint.
2. Conservación del checkpoint anterior como respaldo.
3. Rechazo de rutas e índices manipulados.
4. Recuperación desde el respaldo cuando el archivo principal está dañado.
5. Liberación explícita del objeto de prueba para evitar fugas de recursos al cerrar el proceso.

El workflow `.github/workflows/windows.yml` importa el proyecto, ejecuta las pruebas de persistencia, inicia el juego con GL Compatibility bajo una pantalla virtual, falla ante errores/advertencias inesperadas del motor y valida que el archivo exportado tenga cabecera PE (`MZ`). Una ejecución verde es la condición para entregar una compilación nueva.

## Límites conocidos

El escenario y los personajes siguen siendo un prototipo de geometría procedural. No se incluyen modelos, voces, música ni texturas de la franquicia sin licencia. La exportación de CI no convierte esos recursos provisionales en arte final.


## Supervivencia y provisiones

- Hambre e hidratación disminuyen con el tiempo; correr y moverse acelera el consumo.
- Llegar a cero en cualquiera de las necesidades reduce la salud, con mayor penalización por deshidratación.
- `Q` consume una ración y `R` consume agua; ambas acciones comprueban inventario y evitan desperdiciar suministros cuando el medidor está lleno.
- Hambre, hidratación e inventario se guardan en el checkpoint. Los archivos antiguos se migran al cargarse con necesidades completas y dos unidades iniciales de cada provisión.
- Las pruebas verifican persistencia, consumo, agotamiento temporal y recuperación desde respaldo.

## Penalizaciones de supervivencia en desplazamiento

- Con hambre crítica (15 % o menos), la velocidad de desplazamiento se multiplica por 0,85 y el coste de resistencia al correr por 1,20.
- Con hidratación crítica (15 % o menos), la velocidad se multiplica por 0,72 y el coste de resistencia al correr por 1,35.
- Si ambas necesidades están críticas, los multiplicadores se combinan (0,612 para velocidad y 1,62 para coste de sprint).
- Los valores vuelven a la normalidad al recuperar las necesidades. La penalización afecta al desplazamiento, no altera las velocidades de enemigos ni la física de salto.
- La suite automatizada comprueba los umbrales individuales, combinados y el estado recuperado.

## Descanso y reabastecimiento en refugios

- Al llegar a la mansión o al Santuario por la progresión principal, Subaru recupera 20 puntos de salud y toda la resistencia.
- El descanso restaura 25 puntos de hambre y 30 de hidratación.
- Cada refugio concede como máximo una ración y una unidad de agua por visita; el inventario tiene un límite de cinco unidades por tipo, por lo que nunca se acumulan suministros ilimitados.
- La recuperación se aplica al entrar en el refugio, no al salir ni al repetir interacciones en el mismo objetivo.
- La prueba automatizada verifica recuperación parcial, restauración completa al repetir el descanso y límites de inventario.


## HUD de supervivencia y avance temporal seguro

- El HUD muestra barras separadas para salud, resistencia, hambre e hidratación; los dos medidores de necesidades usan tonos ámbar y azul para distinguirlos visualmente.
- `advance_survival` ignora deltas no finitos, cero o negativos. Esto evita que pausas, pruebas o llamadas defectuosas con tiempo invertido restauren necesidades o salud de forma involuntaria.
- La prueba automatizada comprueba que un delta negativo no modifica hambre, hidratación ni salud.
- El descanso de refugio conserva la recuperación gradual de salud (+20) y resistencia completa; la llegada a la mansión ya no sobrescribe esa recuperación con salud al 100 %.

## Esquema de guardado v2: estado del personaje

- La versión 2 del checkpoint persiste también salud y resistencia, además de objetivo, ruta, recuerdos, hambre, hidratación y provisiones.
- Al cargar un checkpoint antiguo sin salud ni resistencia, ambos valores se migran a 100 % para mantener compatibilidad.
- La validación rechaza recursos que no sean numéricos finitos o estén fuera del intervalo 0–100; los contadores de provisiones mantienen su validación entera y sus límites.
- La prueba de persistencia comprueba escritura, recuperación desde el respaldo con los valores previos de salud/resistencia, y migración de checkpoints antiguos.
- El guardado sigue usando archivo temporal validado y respaldo anterior; una carga dañada no debe reemplazar el último checkpoint válido.

## Economía unificada de resistencia

- Esquivar consume 25 puntos de resistencia y saltar consume 12; ambas acciones usan la misma validación de presupuesto y no pueden dejar la resistencia por debajo de cero.
- Correr consume resistencia según las penalizaciones de hambre e hidratación; la recuperación se centraliza y queda limitada a 100 puntos.
- Con resistencia igual o inferior al 10 %, el desplazamiento se reduce al 75 % hasta recuperarse por encima del umbral.
- Los métodos de consumo y recuperación rechazan cantidades no finitas, cero o negativas. Las pruebas cubren consumo exacto, intento de sobregiro, agotamiento, recuperación, límite superior y entradas inválidas.

## Esquiva precisa y ventana de contraataque

- Si Subaru mantiene una esquiva activa cuando conecta un golpe cercano (menos de 2,4 m), evita el daño y recupera 8 puntos de resistencia.
- La esquiva precisa elimina el retraso de recuperación de resistencia para permitir aprovechar la apertura y escapar; no causa daño directo al enemigo.
- Si no hay esquiva activa, el golpe cercano conserva el daño de 34 puntos. Los golpes fuera de alcance no dañan ni conceden recompensa.
- La resolución se concentra en `resolve_incoming_attack` para probarla sin iniciar una escena gráfica.
- Las pruebas cubren esquiva precisa, golpe recibido, distancia fuera de alcance y distancia no finita.


## Bloqueo defensivo y gestión de resistencia

- Mantener **C** mientras se mueve activa una guardia defensiva y reduce la velocidad de desplazamiento al 65 %; no se puede esprintar mientras se cubre.
- Si un ataque cercano conecta durante la guardia, se consumen 18 puntos de resistencia y el daño se reduce de 34 a 10.
- Si no quedan al menos 18 puntos, la guardia no absorbe el golpe y se aplica el daño completo. La esquiva precisa conserva prioridad sobre la guardia.
- La guardia no bloquea ataques fuera de alcance ni modifica el comportamiento del enemigo.
- Las pruebas automatizadas verifican daño reducido, coste exacto de resistencia y fallo de guardia por agotamiento.


## Ventana de vulnerabilidad tras esquiva precisa

- Una esquiva precisa en el impacto de un ataque cercano interrumpe el ataque y deja al perseguidor aturdido durante 1,25 segundos.
- Durante esa ventana el enemigo no persigue ni inicia otro ataque; el indicador de amenaza cambia a cian para comunicar la apertura.
- El aturdimiento se actualiza con tiempo positivo finito y llega a cero sin valores negativos. Se reinicia al comenzar una persecución nueva.
- La suite automatizada comprueba la duración inicial, el avance temporal, el rechazo de deltas no finitos y el fin exacto de la ventana.


## Contraataque durante aturdimiento

- Durante el aturdimiento de 1,25 s tras una esquiva precisa, pulsa **F** a una distancia máxima de 3 m para ejecutar un contraataque de separación.
- El contraataque consume 20 puntos de resistencia, termina la ventana de aturdimiento y retrasa el siguiente ataque enemigo 1 s; no añade daño ni recursos sin animación/telemetría de impacto.
- Fuera de alcance, sin aturdimiento, sin persecución activa o con menos de 20 puntos de resistencia, la acción falla sin consumir resistencia.
- La prueba automatizada cubre alcance inválido, ejecución correcta, coste exacto y rechazo por resistencia insuficiente.


## Recuperación de resistencia durante la guardia

- Mantener la guardia reduce la regeneración pasiva de resistencia a 4 puntos por segundo, frente a 12 al moverse sin guardia y 22 al permanecer quieto.
- La guardia sigue consumiendo 18 puntos al bloquear un impacto; la regeneración lenta evita que mantener la postura recupere rápidamente el coste mientras se permanece protegido.
- La prueba automatizada valida las tres tasas para conservar el intercambio entre defensa, movilidad y recuperación.


## Tratamiento de campo y economía de provisiones

- La tecla **T** permite preparar un tratamiento fuera de combate si Subaru tiene menos de 100 puntos de salud y al menos una ración y una unidad de agua.
- La preparación consume ambos suministros en una sola operación y restaura 20 de salud, 18 de hambre y 22 de hidratación, con topes de 100.
- No se permite preparar el tratamiento durante una persecución, con salud completa o sin cualquiera de los dos suministros. Las comprobaciones ocurren antes de modificar inventario para evitar consumos parciales.
- Las pruebas cubren preparación correcta, coste exacto, falta de agua, bloqueo durante peligro y salud completa.

## Control de movimiento en tercera persona

- El desplazamiento horizontal usa aceleración y frenado progresivos en vez de fijar instantáneamente la velocidad, conservando la velocidad vertical de salto/gravedad.
- La aceleración en suelo es de 28 unidades/s²; al soltar dirección, el frenado es de 32 unidades/s². En el aire, el control direccional se limita a 10 unidades/s² y la fricción aérea a 2,5 unidades/s².
- La esquiva usa una aceleración de 60 unidades/s² para conservar una respuesta rápida sin un cambio instantáneo de velocidad.
- steer_horizontal_velocity es una función pura y validada: ignora deltas no finitos/no positivos y elimina el componente vertical de la entrada horizontal.
- La suite comprueba aceleración, frenado, control aéreo, respuesta de esquiva y delta inválido. El workflow ejecuta estas pruebas antes del smoke test GL Compatibility y la exportación Windows.


## Entrada de salto sin auto-salto

- El salto ahora responde al flanco de pulsación de Espacio, no al estado mantenido de la tecla.
- Mantener Espacio durante un aterrizaje no dispara un segundo salto; es necesario soltar y volver a pulsar.
- `consume_jump_press` centraliza el estado de la tecla y permite probar la secuencia de pulsar, mantener, soltar y volver a pulsar sin iniciar la escena.
- La suite automatizada comprueba que una pulsación sostenida no genera saltos repetidos y que una nueva pulsación después de soltar sí se acepta.


## Penalización reversible por heridas críticas

- Con salud igual o inferior al 25 %, el desplazamiento se reduce al 80 %; no inmoviliza al personaje.
- Mientras la salud permanezca en ese umbral, correr cuesta un 25 % más de resistencia y la recuperación pasiva de resistencia baja al 75 % de su tasa habitual.
- Al superar el 25 % de salud, los tres modificadores vuelven inmediatamente a 1,0. No se alteran el daño recibido ni la salud máxima.
- La penalización se combina multiplicativamente con hambre, hidratación y agotamiento, manteniendo el renderizador GL Compatibility y sin añadir coste gráfico.
- Las pruebas cubren el umbral inclusivo del 25 % y la recuperación justo por encima del umbral.


## Limpieza de estado transitorio al reiniciar o volver por muerte

- `reset_transient_combat_state()` limpia guardia, pulsaciones mantenidas, salto, esquiva, enfriamiento, aturdimiento, preparación del ataque y retraso de recuperación.
- Se ejecuta al reiniciar la historia y al regresar por muerte; el checkpoint narrativo y los recursos persistentes conservan su lógica existente.
- Evita que una tecla mantenida antes de morir se interprete como una pulsación nueva al reaparecer, y evita que el enemigo herede una ventana de aturdimiento o un ataque pendiente.
- La prueba automatizada inicializa todos los indicadores transitorios y verifica que el método los restablece sin depender de la escena 3D.

## Reemplazo seguro de checkpoints en Windows

- Antes de publicar un guardado se valida el archivo temporal completo.
- Si el checkpoint principal es válido, el respaldo anterior se rota y el principal pasa a `.bak`; esto evita intentar renombrar sobre un destino existente, operación que falla en Windows.
- Si el principal está dañado, se elimina únicamente después de validar el temporal y se conserva intacto el último `.bak` válido.
- Si falla la publicación después de rotar un principal válido, se intenta restaurar el respaldo al nombre principal.
- Las pruebas cubren la reparación de un principal corrupto conservando el respaldo y dos guardados consecutivos que rotan correctamente la copia anterior.
- La comprobación se ejecuta en el workflow de Windows export (runner Linux), por lo que valida la lógica de archivos, pero la prueba final sobre el comportamiento del sistema de archivos NTFS sigue siendo una comprobación manual recomendada.


## Salto con tolerancia de aterrizaje y bordes

- El salto conserva el disparo por flanco de Espacio: mantener la tecla no genera saltos repetidos.
- Se añade una ventana de buffer de 0,12 s para registrar una pulsación justo antes de aterrizar y ejecutarla al tocar suelo.
- Se añade una ventana coyote de 0,12 s después de abandonar un borde, permitiendo saltar durante ese breve margen.
- Cada salto exitoso sigue consumiendo 12 puntos de resistencia mediante el presupuesto común; si no hay resistencia suficiente, no se ejecuta.
- Ambas ventanas se limpian al reiniciar la historia o reaparecer tras una muerte.
- Las pruebas cubren pulsación anticipada, salto durante coyote time, coste de resistencia, rechazo por resistencia insuficiente y limpieza de temporizadores.


## Muerte por agotamiento fuera de combate

- La pérdida de salud por hambre o deshidratación ahora se resuelve también cuando no hay una persecución activa. Antes, la comprobación de muerte estaba dentro del bloque de combate y podía dejar a Subaru con salud cero sin activar el retorno por muerte.
- `should_return_from_noncombat_death()` separa la condición comprobable de la transición de escena: solo devuelve verdadero con salud igual a cero o inferior y sin amenaza activa.
- `_physics_process` evalúa esta condición inmediatamente después de avanzar la supervivencia, ejecuta el retorno por muerte y termina ese frame antes de procesar movimiento o entradas.
- Las pruebas cubren salud agotada fuera de combate, salud agotada durante una amenaza (que conserva la resolución de combate) y salud positiva.
