# engineering-rules

Mis reglas base. Valen en cualquier proyecto y no nombran ninguno.

Cómo se usa:
- El agente lee este archivo completo antes de diseñar y antes del push.
- Antes del push, un subagente que no escribió el código revisa el diff regla por regla y responde: cumple / no cumple / no aplica, con ruta:línea.
- Si en un review se escapa algo real que ninguna regla cubría, se agrega una regla. Si ya había regla y aun así se escapó, se mejora su "Cómo se revisa".
- Sin nombres de personas, PRs, tickets, repos ni comandos de un proyecto.

Reglas por proyecto:
- Un proyecto puede tener su propio archivo encima de este. Ese archivo agrega reglas, cambia reglas o apaga reglas, siempre por nombre.
- Se lee primero este archivo y luego el del proyecto. Donde choquen, gana el del proyecto.
- Para decidir dónde va una regla nueva: si la defendería en mi siguiente trabajo, va aquí; si solo existe porque ese equipo la pide, va en el del proyecto.

Formato de cada regla: qué exige, por qué, mal, bien, cómo se revisa.

---

## 1. FP idiomático

### pure-decisions
Las decisiones son funciones puras: mismos datos, mismo resultado, sin tocar nada de afuera.
- Mal: una función que lee estado global o lo cambia mientras decide.
- Bien: `decide(state, command)` regresa el resultado y no cambia nada.
- Cómo se revisa: cada función de decisión se puede llamar dos veces seguidas con el mismo resultado.

### no-mutation
No se cambian argumentos ni datos compartidos. Se regresa un valor nuevo.
- Mal: `items.push(item); return items`
- Bien: `return [...items, item]`
- Cómo se revisa: buscar `push`, `splice`, `sort` sin copia y asignaciones a propiedades de argumentos.

### errors-as-values
Las fallas esperadas se regresan como valores con código fijo. `throw` es solo para errores de programación.
- Por qué: una falla que se regresa obliga a quien llama a decidir qué hace.
- Mal: `throw new Error("timeout")` en un camino esperado.
- Bien: `return Result.Error(SaveFailure.TIMEOUT)`
- Cómo se revisa: cada `throw` y cada `catch` del diff dice por qué no es un valor.

### use-the-constructors
Los resultados y opcionales se arman con los constructores del tipo que ya usa el proyecto y se encadenan con sus métodos. Datos primero, sin helpers tipo pipe.
- Mal: `return { ok: false, error }`
- Bien: `return Result.Error(error)` y luego `.map(…).flatMap(…)`
- Cómo se revisa: buscar objetos de resultado armados a mano.

### compose-small-functions
Funciones chicas, con un solo trabajo, que se combinan. Nada de una función larga con banderas.
- Mal: `save(report, true, false)`
- Bien: dos funciones con nombre propio.
- Cómo se revisa: ningún parámetro booleano que cambie lo que hace la función.

### names-say-what-it-does
Nombres cortos que digan lo que hace, con el vocabulario que ya usa el repo y la industria. Lo que deriva datos del estado empieza con `select`.
- Mal: nombres inventados, sustantivos abstractos, nombres kilométricos.
- Cómo se revisa: por cada nombre nuevo, señalar uno igual o parecido que ya exista en el repo o en una librería conocida.

### classes-stay-thin
Donde la arquitectura obliga a usar clases, el método solo delega a funciones puras.
- Cómo se revisa: la lógica de cada método nuevo vive en una función que se prueba sin crear la clase.

### effects-at-the-edges
Red, tiempo, azar y almacenamiento solo se tocan en los bordes. Las decisiones son funciones puras.
- Por qué: lo puro se prueba sin simular nada y no tiene carreras.
- Mal: `Date.now()` o una llamada de red dentro de una regla.
- Bien: la regla recibe la hora o la respuesta como argumento.
- Cómo se revisa: buscar llamadas a reloj, azar, red y almacenamiento en dominio y aplicación.

### thin-ui
Los componentes pintan y avisan. No deciden reglas de negocio.
- Por qué: una regla dentro de un componente no se puede probar ni reusar.
- Mal: un `if` de permisos y estado dentro del JSX.
- Bien: un selector regresa qué pintar y el componente solo lo pinta.
- Cómo se revisa: cada condición del JSX se responde con un dato ya derivado.

---

## 2. Correcto por construcción

### no-boolean-state
El estado y lo que se pinta son uniones con `tag`. Nada de booleanos sueltos.
- Por qué: dos booleanos permiten combinaciones que no existen.
- Mal: `{ isSaving: boolean; isSaved: boolean }`
- Bien: `{ tag: "Idle" } | { tag: "Saving" } | { tag: "Saved" }`
- Cómo se revisa: buscar `boolean` en los tipos de estado del diff.

### exhaustive-tag-match
Toda decisión sobre un `tag` cubre todos los casos, y el compilador truena si falta uno.
- Mal: `if (vm.tag === "Saved") … else …`
- Bien: `switch` con `default` de tipo `never`, o el `match` del tipo.
- Cómo se revisa: agregar un caso temporal a la unión y ver que no compila.

### make-the-error-impossible
Si algo debe pasar siempre, el tipo lo obliga. No depende de que alguien se acuerde de llamarlo.
- Mal: "hay que llamar a `validate()` antes de `send()`".
- Bien: `send` solo acepta un valor que únicamente `validate` puede crear.
- Un tipo marcado no basta si cada llamador tiene que llamar al convertidor para obtenerlo: sigue siendo "acordarse", solo que con otro nombre.
- Cómo se revisa: por cada "hay que acordarse de…", decir qué tipo lo obliga. Contar cuántos archivos llaman al convertidor: si son más que su dueño, la regla no se cumple.

### one-owner-per-conversion
Una conversión obligatoria la hace una sola pieza: la que arma el resultado. Los llamadores le pasan el dato crudo y no saben que la conversión existe.
- Por qué: si cada llamador convierte antes de llamar, el siguiente que se agregue lo va a olvidar.
- Mal: cada adaptador llama `toWire(html)` y luego arma sus variables.
- Bien: `buildVariables(id, html)` convierte adentro; ningún adaptador conoce `toWire`.
- Si lo que se transforma al guardar se revierte al leer, el mismo dueño expone un par leer/escribir y el tipo lo exige: una sola entrada en cada dirección, para que ningún camino de carga se la salte.
- Mal (ida y vuelta): se convierte al guardar, y una de las pantallas que cargan lee lo guardado sin revertirlo.
- Bien (ida y vuelta): lo guardado tiene un tipo propio que solo la lectura del par sabe abrir.
- Cómo se revisa: el convertidor solo se llama desde su archivo dueño. Si hay vuelta, cada camino de carga pasa por la lectura del par; el tipo guardado no se puede usar sin ella.

### guard-what-types-cannot
Cuando el tipo no alcanza a cerrar el hueco, lo cierra una prueba de arquitectura: recorre el código y truena si el patrón aparece fuera de su archivo dueño.
- Por qué: hay huecos que el compilador no ve, como un campo que el esquema declara como texto simple.
- Bien: la prueba lista los archivos permitidos y falla con cualquier otro que arme el objeto a mano.
- Cómo se revisa: la prueba existe, y al volver a poner la línea vieja en un archivo, falla.

### encode-the-invariant
Se escribe la condición que de verdad importa, no una que se le parece.
- Por qué: la condición parecida coincide en los casos de prueba y falla en los que el usuario arma desde la pantalla.
- Mal: revisar "la tabla tiene filas" cuando lo que importa es "todas las filas cubren el mismo número de columnas".
- Bien: la condición dice la regla tal cual, y se prueba con lo que el usuario puede provocar desde la UI: combinar, borrar, pegar, deshacer.
- Cómo se revisa: por cada condición nueva, escribir en una frase la regla que protege y señalar la prueba que la rompe como lo haría el usuario.

### one-rule-one-place
Si varios caminos deben decidir lo mismo, todos leen una sola función. La condición no se repite en cada uno.
- Por qué: la copia que nadie actualizó es la que decide mal.
- Mal: la página y el panel calculan cada uno "quién puede entrar".
- Bien: los dos llaman a la misma función.
- Cómo se revisa: buscar la misma condición escrita en más de un lugar del diff.

### distinct-types-for-lookalikes
Los valores que se confunden fácil tienen tipos distintos: identificadores de cosas diferentes, unidades, conteos.
- Por qué: dos identificadores que son ambos `string` se pueden cruzar sin que nadie lo note.
- Mal: `load(orderId: string, userId: string)`
- Bien: un tipo propio para cada identificador, y el compilador rechaza el cruce.
- Cómo se revisa: ninguna función nueva recibe dos argumentos del mismo tipo primitivo que signifiquen cosas distintas.

### unknown-is-its-own-case
Un valor que no se conoce (un estado nuevo del servidor, una configuración rara) es un caso propio. Nunca cae en el caso por defecto de otro.
- Mal: un estado desconocido se trata como "borrador".
- Bien: caso `Unknown`, con su pantalla decidida.
- Cómo se revisa: prueba con un valor que no está en las constantes.

### missing-is-not-zero
Lo que no llegó no es cero, ni vacío, ni falso. Se guarda y se pinta como "no hay dato".
- Por qué: un cero inventado se lee como un dato real.
- Mal: `count ?? 0` pintado como "0 imágenes".
- Bien: opcional hasta el borde, y la UI dice que no se sabe.
- Cómo se revisa: cada valor por defecto del diff dice por qué es correcto inventarlo.

### no-text-compare
Nunca decidir comparando textos que pueden cambiar. Solo códigos fijos.
- Mal: `error.message.includes("permission")`
- Bien: `error.code === SaveFailure.NO_PERMISSION`
- Cómo se revisa: buscar `.includes(`, `.startsWith(` y comparaciones contra textos.

### no-magic-strings
Los valores fijos viven en constantes con nombre.
- Cómo se revisa: el chequeo de calidad del repo.

### single-source
Un dato vive en un solo lugar. Lo demás se deriva.
- Por qué: dos copias terminan diciendo cosas distintas.
- Mal: copiar a estado local algo que ya vive en el store.
- Si un motor o librería ya mantiene ese dato en todas sus operaciones (anchos, posiciones, ids), se lee de su modelo. Un estado propio al lado se desfasa en la primera operación que no se replicó.
- Mal: un arreglo propio de anchos de columna junto a la tabla del motor, que se desfasa al insertar o borrar una columna.
- Bien: leer los anchos del modelo del motor, que ya los ajusta en cada operación.
- Cómo se revisa: por cada estado local o ref nuevo, decir de quién es ese dato. Si acompaña a una estructura de un motor, decir por qué el modelo del motor no alcanza.

---

## 3. Estructura

### earn-the-abstraction
Una abstracción se gana con una necesidad real. Nada de interfaces, puertos o capas por si acaso.
- Por qué: la abstracción adelantada adivina mal y luego estorba.
- Mal: una interfaz con una sola implementación y ningún plan de otra.
- Bien: código directo; se extrae cuando aparece el segundo caso real.
- Cómo se revisa: cada interfaz o capa nueva señala sus dos usos reales.

### ask-the-owner
Si otro módulo define una regla (qué cuenta como X), se le pide por un puerto inyectado. No se copia su definición ni se importan sus internos.
- Por qué: la copia se queda vieja cuando el dueño cambia la regla, y el import de internos amarra los dos módulos.
- Mal: repetir aquí la condición de "documento terminado", o importar la función interna del módulo que la define.
- Bien: recibir `isFinished(doc)` por un puerto que el módulo dueño implementa. Este puerto sí se gana: la regla tiene otro dueño.
- Cómo se revisa: ninguna condición del diff repite una que vive en otro módulo, y ningún import entra a los internos de otro módulo.

### group-by-feature
El código se agrupa por lo que hace, no por capa técnica.
- Por qué: un cambio de una feature debería tocar una carpeta, no cinco.
- Cómo se revisa: contar cuántas carpetas de primer nivel toca el cambio.

### read-recorded-decisions
Antes de diseñar se leen las decisiones que el repo ya tiene escritas y sus pruebas de arquitectura. El diseño dice cuáles aplican.
- Por qué: lo que el repo ya decidió y el cambio ignora es un hallazgo seguro en el review.
- Cómo se revisa: el diseño cita cada decisión que aplica, con ruta:línea, y un ejemplo del repo que ya la cumple.

### follow-the-existing-shape
Una pieza nueva va donde el patrón del repo pone piezas iguales. No se inventa otra forma de carpeta o de agrupar.
- Por qué: la estructura distinta es lo primero que se marca en un review.
- Cómo se revisa: señalar una pieza hermana que ya exista y comparar ubicación y nombre.

---

## 4. Cuidar al usuario

### act-on-what-was-shown
Una confirmación actúa solo sobre lo que mostró al abrirse. Si eso cambió mientras estaba abierta, no envía.
- Por qué: el usuario acepta lo que leyó, no lo que hay ahora.
- Mal: al aceptar, volver a preguntar al estado qué hacer.
- Bien: la confirmación guarda lo que ofreció y solo actúa sobre eso.
- Cómo se revisa: prueba donde el dato cambia con la confirmación abierta.

### never-lose-work-silently
Lo que el usuario escribió nunca se pierde sin avisarle.
- Cómo se revisa: por cada camino que reemplaza, borra o recarga contenido, decir qué pasa con lo no guardado.

### fail-closed
Si no se puede saber (dato faltante, ambiguo o que no se pudo leer), no se actúa y se dice. Nunca se toma como "todo bien".
- Mal: no se pudo leer el permiso, así que se muestra el botón.
- Bien: sin el dato, la acción no está disponible y la pantalla dice por qué.
- Cómo se revisa: por cada lectura que puede fallar, decir qué se hace sin ella.

### failure-keeps-last-good
Si una escritura falla, queda lo que había antes. Nunca un estado a medias.
- Cómo se revisa: prueba donde la escritura falla y el estado es igual al de antes.

---

## 5. Seguridad

### no-personal-data-in-logs
Nada de datos personales en logs, URLs, analítica ni mensajes de error.
- Mal: registrar el objeto completo de un registro al fallar.
- Bien: registrar el código de la falla y un identificador interno.
- Cómo se revisa: revisar cada log, evento de analítica y parámetro de URL nuevo.

### sanitize-outside-content
Todo contenido que entra de afuera (pegado, plantillas, servidor) se limpia antes de pintarse como HTML.
- Por qué: lo que se pinta sin limpiar puede ejecutar código ajeno.
- Cómo se revisa: buscar inserciones de HTML crudo en el diff y decir quién lo limpió.

### permission-is-checked-twice
Ocultar un botón no es seguridad. El servidor decide; la UI solo acompaña y sabe qué hacer cuando el servidor rechaza.
- Cómo se revisa: cada acción con permiso tiene prueba del rechazo del servidor.

---

## 6. Fronteras

### parse-at-the-boundary
Lo que llega de afuera se valida y se convierte a tipos del dominio en el adaptador. Adentro no hay datos a medio validar.
- Mal: usar la respuesta cruda del servidor en un componente.
- Bien: el adaptador regresa el tipo del dominio o una falla con código.
- Cómo se revisa: ningún tipo crudo del servidor sale de infraestructura.

### dates-carry-their-zone
Las fechas viajan con su zona horaria y se convierten en un solo lugar.
- Por qué: una fecha corrida un día es un error que nadie nota hasta que cuesta.
- Cómo se revisa: prueba con una fecha cerca de medianoche en otra zona.

---

## 7. Accesibilidad

### keyboard-and-focus
Todo se puede hacer con teclado, y al cerrar un diálogo o menú el foco regresa a donde estaba.
- Cómo se revisa: prueba de punta a punta del flujo solo con teclado.

### state-is-announced
Deshabilitado, cargando y error se dicen con atributos, no solo con color u opacidad.
- Mal: una fila atenuada que solo cambia de opacidad.
- Bien: la misma fila con su atributo de deshabilitado.
- Cómo se revisa: cada estado visual nuevo tiene su atributo.

---

## 8. Concurrencia y red

### one-operation-at-a-time
Un mismo recurso tiene una sola operación en curso. La segunda se rechaza o espera.
- Por qué: dos escrituras a la par dejan un estado que nadie decidió.
- Cómo se revisa: prueba de doble clic y de dos acciones distintas seguidas.

### reread-before-write
Antes de mandar una escritura se relee el estado del que depende.
- Por qué: lo que hay en pantalla puede ser viejo; otra persona u otra pestaña pudo cambiarlo.
- Cómo se revisa: prueba donde el dato cambia entre abrir y enviar.

### drop-stale-responses
Una respuesta que ya no corresponde a lo que se está viendo se descarta. Respuesta y petición se ligan con un identificador que pone quien pide, nunca comparando horas.
- Cómo se revisa: prueba con dos peticiones cuyas respuestas llegan en orden invertido, y otra con una respuesta duplicada.

### every-outcome-has-a-screen
Cada operación de red tiene decidido qué ve el usuario en: éxito, error del servidor, sin permiso, sin conexión, red colgada y respuesta tarde.
- Cómo se revisa: la tabla de resultados está en la descripción del PR y cada fila tiene prueba.

### world-changes-while-open
Todo lo que se abre y espera (diálogo, selector, menú) tiene su tabla de estado por evento, con estos eventos: otra pestaña cambia el dato, cambia el registro, llega una respuesta tarde, se desmonta.
- Por qué: se modela lo que pasa después de enviar y se olvida lo que pasa entre el clic y el envío.
- Cómo se revisa: la tabla existe y cada celda dice qué pasa.

### pick-the-right-tool-for-the-states
Cuánto se modela depende de cuántos actores tocan lo mismo:
- Un actor, una petición y su respuesta: pruebas normales.
- Algo que se abre y espera: tabla de estado por evento (`world-changes-while-open`).
- Dos o más actores que se cruzan sobre el mismo recurso (usuario, respuestas del servidor, otra pestaña, guardado automático, temporizadores): modelo formal (TLA+ o similar) antes de escribir código.
- Por qué: las combinaciones de orden entre varios actores no se pueden imaginar a mano; un modelo las recorre todas.
- Cómo se revisa: el diseño lista los actores y dice cuál de los tres casos es.

### model-only-when-it-pays
El modelo formal se usa solo si se cumplen las tres: hay varios actores cruzándose, un orden malo causa daño al usuario o pérdida de trabajo, y el estado vive más allá de un componente.
- Mal: un modelo formal para "elegir y reemplazar", con un solo actor.
- Bien: modelo formal para guardar, enviar y deshacer sobre el mismo documento con respuestas tardías.
- Cómo se revisa: si falta una de las tres, no hay modelo y basta la tabla.

### model-where-the-bugs-live
El modelo cubre todo el camino, desde que el usuario pulsa hasta que el servidor responde, no solo lo que pasa después de enviar.
- Por qué: se modela el motor y los errores aparecen en los pasos de la UI que quedaron fuera.
- Cómo se revisa: cada paso que espera al usuario (confirmaciones, selectores) es un estado del modelo o tiene su tabla.

### model-the-failures
El modelo incluye lo que sale mal: respuesta perdida, duplicada, fuera de orden, tarde, sin conexión y recarga a media operación.
- Cómo se revisa: cada una es una acción del modelo, no un comentario.

### invariants-in-plain-words
Antes del modelo se escriben sus reglas en una frase cada una, de dos tipos: lo que nunca debe pasar y lo que siempre debe terminar.
- Bien: "nunca hay dos operaciones a la vez sobre el mismo documento"; "toda operación termina en éxito o en una falla visible, nunca se queda atrapada".
- Cómo se revisa: cada frase es una regla que el modelo verifica, y están en la descripción del PR.

### model-and-code-agree
Cada acción del modelo tiene su función o evento con el mismo nombre en el código, y las reglas del modelo se repiten como pruebas.
- Por qué: un modelo que no se parece al código prueba otro sistema.
- Cómo se revisa: tabla de acción del modelo contra función del código; cada camino malo que el modelo encontró queda como caso fijo.

### model-stays-out-of-the-way
El modelo es herramienta de diseño. Al PR entran sus reglas y sus pruebas; el modelo mismo solo si el equipo lo va a mantener.
- Por qué: un modelo que nadie mantiene envejece y estorba la revisión.
- Cómo se revisa: el PR no depende de leer el modelo para entenderse.

### everything-started-is-stopped
Todo lo que se arranca se detiene: escuchas, temporizadores, observadores, suscripciones y trabajo asíncrono se limpian al desmontar.
- Por qué: lo que sobrevive a su componente actúa sobre algo que ya no existe.
- Cómo se revisa: por cada arranque del diff, señalar su limpieza.

### actions-in-handlers
Lo que pasa porque el usuario hizo algo va en el manejador del evento. Los efectos son solo para sincronizar con algo de afuera.
- Por qué: un efecto que reacciona a estado se vuelve a disparar cuando nadie lo esperaba.
- Mal: un efecto que abre un flujo cuando cambia una selección.
- Bien: el clic abre el flujo.
- Cómo se revisa: cada efecto nuevo dice con qué sistema de afuera sincroniza.

### check-again-after-waiting
Quien decide esperar a que algo termine vuelve a revisar el estado después de registrarse para esperar.
- Por qué: si lo esperado termina entre "decidí esperar" y "me registré", el aviso ya pasó y la espera no acaba nunca.
- Mal: ver que hay un guardado en camino y luego suscribirse a su fin.
- Bien: suscribirse y volver a leer el estado; o un tiempo límite que relee.
- Cómo se revisa: prueba donde lo esperado termina justo antes de registrar la espera.

### read-current-not-captured
Un trabajo asíncrono lee el valor actual cuando corre, no el que capturó al arrancar.
- Por qué: al terminar la espera, lo capturado ya puede ser viejo.
- Mal: un callback que usa la selección que había cuando se creó.
- Bien: leerla del estado en el momento de usarla.
- Cómo se revisa: por cada callback asíncrono nuevo, decir de dónde lee cada dato que usa.

### reject-keeps-session
Un rechazo de permiso del servidor no saca al usuario de su sesión.
- Cómo se revisa: prueba del rechazo, decidido por código y no por texto.

### safe-to-retry
Reintentar una escritura no la aplica dos veces.
- Cómo se revisa: prueba donde la respuesta se pierde y el usuario reintenta.

### set-the-whole-value
Con un solo dueño del estado, se manda el valor completo en vez de pasos. Con varios escribiendo a la vez, se mandan eventos con identificador.
- Por qué: un reintento de pasos duplica o deja el cambio a medias; un valor completo no.
- Mal: `insert(list, 1, item)` y luego `remove(list, 3)`.
- Bien: `set(list, [a, item, c])`; o `record({ id, amount })` cuando hay varios escritores.
- Cómo se revisa: por cada escritura nueva, decir quién más escribe ese dato y qué pasa si se reintenta.

### every-request-has-a-timeout
Ninguna petición espera para siempre, y se cancela al salir de la pantalla.
- Mal: una pantalla en "cargando" sin fin.
- Bien: tiempo límite con su resultado decidido, y cancelación al desmontar.
- Cómo se revisa: prueba con una petición que nunca responde.

### retry-only-what-is-safe
El reintento automático es solo para lecturas. Las escrituras las reintenta el usuario.
- Por qué: una escritura repetida sola puede aplicar algo que el usuario ya no quería.
- Cómo se revisa: ninguna escritura del diff tiene reintento automático.

---

## 9. Código seguro

### bound-everything
Todo lo que se repite tiene tope: ciclos, reintentos, sondeos, colas y listas que crecen.
- Por qué: lo que no tiene tope, un día no termina.
- Mal: reintentar hasta que funcione.
- Bien: máximo de intentos y un resultado decidido al agotarlos.
- Cómo se revisa: por cada ciclo, reintento o sondeo del diff, señalar su tope.

### assert-what-must-be-true
Lo que el código da por hecho se comprueba en el punto donde se usa, y si no se cumple, truena fuerte en vez de seguir con datos malos.
- Por qué: una falla ruidosa se encuentra; una silenciosa llega al usuario.
- Mal: `if (!report) return` en un lugar donde el reporte siempre debe existir.
- Bien: una comprobación que falla con un mensaje claro y queda registrada.
- Las comprobaciones son para supuestos del programador. Lo que entra de afuera no se comprueba así: se valida en la frontera y regresa una falla.
- Cómo se revisa: cada salida silenciosa del diff dice si es un caso esperado o un supuesto roto.

### no-escape-hatches
Compilador en modo estricto y cero avisos. Nada de `any`, conversiones forzadas ni comentarios que apagan una regla, salvo con una línea que diga por qué.
- Por qué: cada atajo apaga justo la revisión que iba a encontrar el error.
- Cómo se revisa: buscar `any`, `as `, `!` al final de expresiones y comentarios que apagan reglas.

### no-ignored-results
Ningún resultado ni promesa se queda sin atender.
- Mal: llamar una función que puede fallar y no mirar lo que regresa.
- Bien: cada resultado se maneja o se regresa a quien llama.
- Cómo se revisa: buscar promesas sin `await` ni manejo, y resultados que nadie lee.

### handle-where-you-can-act
Una falla se maneja en la capa que puede hacer algo con ella. No se atrapa solo para registrarla y volver a lanzarla.
- Cómo se revisa: cada `catch` del diff hace algo más que registrar.

### errors-say-what-to-do
Un mensaje de error para el usuario dice qué pasó y qué puede hacer.
- Mal: "Ocurrió un error."
- Bien: "No se pudo guardar. Tu texto sigue aquí; intenta de nuevo."
- Cómo se revisa: leer cada mensaje nuevo sin ver el código y saber qué hacer.

### units-in-names
Los números llevan su unidad en el nombre.
- Mal: `timeout = 30`
- Bien: `timeoutMs = 30_000`
- Cómo se revisa: cada número de tiempo, tamaño o cantidad nuevo dice su unidad.

---

## 10. Casos borde

### visual-needs-a-browser
Todo lo visual o que depende de tiempo se prueba de punta a punta en un navegador real: lo que se ve o se oculta, tamaño y acomodo, desborde, scroll, foco, cierre de diálogos, animaciones.
- Por qué: un DOM simulado no pinta, no mide y todo le pasa al instante; puede dar verde con algo roto en pantalla.
- Mal: afirmar en una prueba unitaria que algo "se ve", "cabe" o "ya cerró".
- Bien: la unitaria cubre la decisión (qué se debe pintar) y la de punta a punta cubre lo que de verdad se ve.
- Cómo se revisa: por cada cambio visual del diff, señalar su prueba de punta a punta.

### empty-and-missing
Cada vista y cada regla dice qué hace sin datos, sin permisos, sin configuración y con lista vacía.
- Cómo se revisa: una prueba por cada uno.

### limits
Cada entrada tiene decidido su máximo, su mínimo y qué pasa al pasarse, igual que el servidor.
- Cómo se revisa: prueba en el límite y uno arriba.

### check-every-reader
Un cambio en datos compartidos se verifica en cada lugar que los lee, no solo donde se quería el arreglo.
- Por qué: el arreglo se ve bien en la pantalla que se estaba viendo y rompe otra app, otro tema o la impresión, que leen el mismo dato.
- Mal: cambiar cómo se guarda un estilo y probar solo en el editor.
- Bien: listar quién lee ese dato (otras apps, temas, impresión, exportes) y probar en cada uno.
- Cómo se revisa: el cambio trae la lista de lectores del dato y la prueba o captura de cada uno.

---

## 11. Pruebas

### cover-every-branch
Las pruebas cubren todas las ramas del código nuevo.
- Cómo se revisa: cobertura de los archivos tocados.

### test-own-code
Las pruebas cubren código propio y la integración, no lo que ya prueba una librería.
- Cómo se revisa: ninguna prueba repite comportamiento de una dependencia.

### a-pass-must-have-run
Un verde solo cuenta si la prueba de verdad corrió y podía fallar.
- Por qué: una suite que no se ejecutó, o una comprobación que no mira nada, también sale en verde.
- Cómo se revisa: reportar cuántas pruebas corrieron, no solo que pasaron.

### distinct-test-data
Los datos de prueba son todos distintos entre sí.
- Por qué: si dos registros tienen los mismos valores, un cruce entre ellos no se ve.
- Mal: dos registros de prueba con el mismo nombre y la misma fecha.
- Bien: cada campo de cada registro con un valor que no se repite.
- Cómo se revisa: revisar los datos de las pruebas que usan más de un registro.

### no-sleep-in-tests
Las pruebas esperan una condición, nunca un tiempo fijo.
- Por qué: una espera fija falla en una máquina lenta y hace lenta la rápida.
- Cómo se revisa: buscar esperas con tiempo fijo en las pruebas del diff.

### tests-never-hit-real-servers
Ninguna prueba llega a un servidor real. Una petición que sale de la máquina hace fallar la prueba.
- Por qué: depende de la red y puede tocar datos reales.
- Cómo se revisa: toda petición de las pruebas tiene su respuesta simulada, y las no simuladas fallan.

### test-both-sides-of-a-flag
Lo que vive detrás de una bandera se prueba encendido y apagado.
- Cómo se revisa: hay prueba para cada lado.

### test-name-says-three-things
El nombre de la prueba dice qué se prueba, en qué situación y qué se espera, en palabras del producto.
- Mal: `works correctly`
- Bien: `sign: with a pending save, waits for it before sending`
- Cómo se revisa: leer solo los nombres y entender qué hace la función.

### test-through-the-front-door
Las pruebas entran por la parte pública y miran el resultado, no los detalles de adentro.
- Por qué: una prueba amarrada a lo de adentro se rompe con cada cambio de forma y no avisa cuando se rompe lo que importa.
- Cómo se revisa: ninguna prueba espía funciones privadas ni revisa el orden de llamadas internas.

### prove-the-test-fails
Una prueba nueva se ve fallar al romper el código que cubre.
- Cómo se revisa: romper la línea, ver el rojo, restaurar. Un recorrido fijo cae siempre; para una prueba al azar se reporta cuántas de 20 corridas cayó.

### count-it-or-randomize-it
Antes de escribir la prueba: ¿la entrada se puede contar? Si se puede contar, se recorre completa. Si no, va al azar (pruebas de propiedades).
- Se puede contar: combinaciones de estados, papeles, permisos, fases y banderas.
- No se puede contar: secuencias de pasos de cualquier largo, texto, documentos anidados.
- Mal: probar "quién ve el botón" con un solo estado, o con estados al azar.
- Bien: todas las combinaciones, tomadas de las constantes del repo.
- Cómo se revisa: los valores del recorrido salen de las constantes, no de listas escritas a mano. Si el recorrido completo no cabe en el tiempo de la prueba, se recorren solo las dimensiones que la regla lee y se dice cuáles quedaron fuera.

### random-never-proves-reach
El azar nunca responde "¿pasé por aquí?". Lo que debe alcanzarse o quedar cubierto va con recorrido o con un prefijo fijo que lleva hasta ahí.
- Por qué: "llegó a ese estado en 500 corridas" es una prueba de suerte y falla sola en el CI.
- Mal: generar pasos al azar y exigir que alguno llegue a cierto estado.
- Bien: prefijo fijo hasta ese estado y, desde ahí, pasos al azar.
- Cómo se revisa: ninguna prueba al azar cuenta casos alcanzados ni exige un mínimo de ellos.

### random-checks-always-rules
El azar es para reglas que deben cumplirse siempre, en cada paso.
- Bien: "una respuesta de otro turno nunca cambia el estado", revisada después de cada paso.
- Cómo se revisa: los caminos generados son válidos por construcción (pasos con precondición, o prefijo fijo más pasos al azar), no filtrados después.

### split-mixed-inputs
Si la entrada mezcla lo contable con lo infinito, se parte: lo contable se recorre y lo infinito va al azar dentro de cada caso.
- Cómo se revisa: ninguna dimensión contable se deja al generador.

### no-luck-knobs
Nada de semilla global ni de subir el número de corridas para que falle menos.
- Por qué: eso esconde la falla, no la arregla.
- Cómo se revisa: buscar semillas fijas y cambios al número de corridas en el diff.

### tests-stand-alone
Ninguna prueba depende de que otra haya corrido antes.
- Cómo se revisa: correr el archivo en orden invertido o una prueba sola.

### failures-say-how-to-repeat
Toda falla dice cómo repetirla: el caso exacto en un recorrido; semilla y camino reducido en una prueba al azar.
- Cómo se revisa: provocar una falla y leer el mensaje.

### keep-the-found-case
Si una prueba al azar encuentra un bug, su camino reducido se queda como caso fijo.
- Cómo se revisa: el arreglo trae la prueba fija con ese camino.

---

## 12. El PR

### say-what-is-missing
La descripción dice lo que falta, lo que va en otros PRs y los casos borde conocidos.
- Por qué: lo que no se dice se levanta como hallazgo.

### decisions-with-evidence
Cada decisión de producto va en la descripción con su referencia.

### promise-only-what-is-enforced
La descripción promete solo lo que algo comprueba solo, y dice hasta dónde llega.
- Mal: "ya no puede pasar".
- Bien: "todas las de hoy pasan por una sola función y una prueba falla si alguna se arma a mano; una nueva hay que agregarla a la lista".
- Cómo se revisa: cada garantía de la descripción señala el tipo o la prueba que la sostiene.

### no-big-push-after-approval
Después de aprobado solo entran arreglos chicos. Lo demás va en otro PR.

---

## Plantilla para una regla nueva

### nombre-en-kebab
Qué exige, en una frase.
- Por qué: el caso que se escapó, descrito sin nombres de personas, PRs, tickets ni repos.
- Mal: …
- Bien: …
- Cómo se revisa: comando o prueba; si no hay, la pregunta exacta que se responde con ruta:línea.
