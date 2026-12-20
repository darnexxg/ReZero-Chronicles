# Verificación técnica

## Renderizado y plataforma

- Motor fijado en Godot 4.3.
- Renderizador Compatibility (OpenGL), adecuado como perfil conservador para equipos con GPU integrada como Radeon Vega 7.
- La exportación de CI produce un ejecutable Windows Desktop; el smoke test se ejecuta en modo headless sobre Linux.

## Persistencia de progreso

El estado de la partida se escribe primero en `user://chronicles.save.tmp`. Antes de sustituir el archivo principal se valida que el diccionario tenga los campos esperados, tipos correctos, ruta reconocida e índice de objetivo dentro del rango. La copia anterior se conserva como `.bak` y la carga intenta recuperar desde la copia si el archivo principal está dañado.

## Pruebas automatizadas

`tests/checkpoint_test.gd` verifica:

1. Escritura y lectura de un checkpoint.
2. Conservación del checkpoint anterior como respaldo.
3. Rechazo de rutas e índices manipulados.
4. Recuperación desde el respaldo cuando el archivo principal está dañado.

El workflow `.github/workflows/windows.yml` importa el proyecto, ejecuta estas pruebas con Godot headless, inicia un smoke test para detectar errores de script y exporta Windows Desktop. La aprobación del workflow es la condición para considerar verificada una nueva compilación.

## Límites conocidos

El escenario y los personajes siguen siendo un prototipo de geometría procedural. No se incluyen modelos, voces, música ni texturas de la franquicia sin licencia. La exportación de CI no convierte esos recursos provisionales en arte final.
