# Decisiones del TP Final

Registro de las decisiones de diseño y de trabajo acordadas entre las dos.
Cada decisión dice **qué** se decidió y **por qué**; si después se cambia, se
edita acá en el mismo PR que hace el cambio.

---

## 1. Convenciones de código y flujo de trabajo

Basadas en lo que ya usamos en TP1 y TP2, para que los módulos que escribimos
en paralelo se conecten sin sorpresas. Los ejemplos de referencia son
`TP2/rtl/result_sender.v` (FSM y cabecera) y `TP2/rtl/top.v` (instancias).

### 1.1 Nombres

| Qué                         | Convención                                            | Ejemplo (TP1/TP2)                                |
| --------------------------- | ----------------------------------------------------- | ------------------------------------------------ |
| Clock y reset               | `clk`, `reset`, **sin prefijo**                       | todos los módulos                                |
| Entradas                    | `i_` + snake_case                                     | `i_result`, `i_tx_full`                          |
| Salidas                     | `o_` + snake_case                                     | `o_w_data`, `o_wr`                               |
| Pulsos de 1 ciclo           | sufijo `_tick`                                        | `o_done_tick`, `s_tick`                          |
| Registros de FSM / datapath | `nombre_reg` (actual) y `nombre_next` (próximo)       | `state_reg`/`state_next`, `data_reg`/`data_next` |
| Cables internos             | snake_case, sin prefijo                               | `rx_data`, `enb_reg_A`                           |
| Parámetros                  | MAYÚSCULAS; anchos con `NB_`                          | `NB_DATA`, `NB_OP`, `CLK_FREQ`                   |
| Estados y constantes        | `localparam` en MAYÚSCULAS                            | `IDLE`, `SEND_RESULT`, `ADD`                     |
| Instancias                  | `u_` + nombre del módulo                              | `u_uart_rx`, `u_result_sender`                   |
| Archivos                    | un módulo por archivo, mismo nombre                   | `uart_rx.v` → `module uart_rx`                   |
| Testbenches                 | `tb_<modulo>.v`, el módulo bajo prueba se llama `dut` | `tb_uart_rx.v`                                   |

Excepciones y aclaraciones:

- **Puertos del `top`**: usan los nombres de la Basys 3 tal como en el `.xdc`
  (`sw`, `led`, `btnL`, `rx`, `tx`), sin `i_`/`o_`, para que coincidan con
  `constraints/`.
- En TP2 hay casos que no siguen la tabla (`in_rx` en `uart_rx`, `snap_result`
  sin `_reg`, `D_BIT` en vez de `NB_`). **El código nuevo sigue la tabla.** Si
  se reutiliza un módulo viejo, se renombra al adaptarlo; si se usa tal cual,
  se deja como está.
- Las instancias se conectan **siempre por nombre** (`.i_data(rx_data)`),
  nunca por posición.
- En los cables internos del `top`, el comentario dice quién la genera y quién
  la usa (`// uart_rx -> interface_rx`), como en `TP2/rtl/top.v`.

### 1.2 Reset

- **Sincrónico y activo alto**: `always @(posedge clk) if (reset) ...`.
  Nunca `posedge reset` en la lista de sensibilidad.
- Todo registro tiene valor de reset explícito, con el ancho correcto
  (`{NB_DATA{1'b0}}`, no `0` suelto, en los buses parametrizados).
- Un solo `reset` global que viene del botón (como `btnD` en TP2). Si hace
  falta otro, por ejemplo el reset del pipeline que dispara la Debug Unit, se
  le da un nombre propio (`i_pipe_reset`) y se anota en este archivo.

### 1.3 FSM en 3 bloques

Igual que `result_sender.v` y `uart_rx.v`:

1. **Registro de estado** (`always @(posedge clk)`, `<=`): reset o
   `x_reg <= x_next`. No lleva lógica adentro.
2. **Próximo estado** (`always @(*)`, `=`): arranca con
   `x_next = x_reg;` para todos los registros (evita latches) y después un
   `case (state_reg)`.
3. **Salidas** (`always @(*)`, `=`): arranca con valores por defecto y después
   un `case (state_reg)`.

Reglas comunes:

- Los estados son `localparam` con ancho explícito (`localparam [1:0] IDLE = 2'b00, ...`).
- Todo `case` tiene `default`. En el bloque 2 vuelve a `IDLE` (recuperación
  ante estados inválidos).
- `<=` solo en bloques con clock; `=` solo en `always @(*)`. Nunca mezclados.

### 1.4 Comentarios

Cada módulo arranca con una cabecera como la de TP2:

```verilog
// =============================================================================
// MODULO: <Nombre legible> (<archivo>.v)
//
// ¿QUE HACE ESTE MODULO?
// <Qué hace, en 2-5 líneas: qué entra, qué sale, cuándo actúa.>
//
// <Secciones opcionales en MAYÚSCULAS si hacen falta: TIMING, HANDSHAKE,
//  PROTOCOLO, DIAGRAMA ASCII de conexiones, etc.>
// =============================================================================
```

Además:

- Cada puerto y cada parámetro lleva un comentario corto al costado.
- Los bloques se separan con banners (`// ---- ESTADOS ----`,
  `// ==== BLOQUE 1: REGISTRO DE ESTADO ====`).
- Los comentarios se escriben en español y explican **por qué**, no repiten el
  código.

### 1.5 Testbenches

- `` `timescale 1ns / 1ps `` en la primera línea y clock de 100 MHz (`always #5 clk = ~clk;`).
- Son autoverificables: un contador `errors` y mensajes `[OK]` / `[ERROR]`
  por caso. Al final se imprime `RESULTADO: TODOS LOS CASOS PASARON` o la
  cantidad de errores, y después `$finish`.
- Cada módulo nuevo entra al repo con su testbench, salvo los que sean puro
  cableado.

### 1.6 Ramas

Mismo esquema que en TP2 (`main` ← `dev-tp2` ← `dev-tp2X-...`):

```
main                       solo entregas / hitos, siempre funcional
 └── dev-tpf               integración del TP final: siempre sintetiza y pasan los tb
      ├── dev-tpf-27-definir-convenciones-de-código-y-flujo-de-ramas
      ├── dev-tpf-<N>-etapa-if
      └── dev-tpf-<N>-fix-alu-sll
```

- **Una rama por issue**, creada desde `dev-tpf` con el botón "Create a
  branch" de la issue en GitHub o a mano con el nombre `dev-tpf-<N>-<descripcion>`.
  Así el número de issue queda en el nombre de la rama.
- Antes de abrir el PR se actualiza la rama con `dev-tpf` (`git merge dev-tpf`)
  y se verifica que compile y que pasen los testbenches que toca.
- Nunca se hace commit directo en `main` ni en `dev-tpf`.
- `dev-tpf` → `main` se mergea en hitos acordados (pipeline integrado, Debug
  Unit andando, entrega final) con un PR propio, como el #24 de TP2.

### 1.7 Pull requests

- PR de `dev-tpf-<N>-...` hacia `dev-tpf`, **revisado y aprobado por la otra**
  antes del merge. Quien abre el PR no lo aprueba.
- Descripción con el formato que ya usamos en TP2:
  - `## Resumen`: qué se agrega o cambia y por qué.
  - `## Cómo se probó`: testbench, captura de la forma de onda o prueba en placa.
  - `Closes #N` al final.
- **Ojo con `Closes #N`**: GitHub solo cierra la issue sola cuando el PR entra a
  la rama por defecto (`main`). En los PRs hacia `dev-tpf` el `Closes #N` queda
  como referencia, pero **la issue se cierra a mano al mergear**. En el PR
  `dev-tpf` → `main` se listan los `Closes #N` pendientes.
- Commits: título corto en imperativo que diga qué cambia (`Add uart_rx FSM`,
  `Agrega generador de inmediatos`). Un commit por cambio lógico.

---

## 2. UART: Velocidad de comunicación (Baud Rate) y reloj

### 2.1 Elección de 115200 baud

- **Qué se decidió:** Usar un baud rate de **115200 baud** (8N1, sobremuestreo 16x) para la UART con el clock de 100 MHz de la Basys 3 (`CLK_FREQ = 100000000`, `BAUD_RATE = 115200`, `OVERSAMPLE = 16`).
- **Por qué:** En TP2 se usó 19200 baud porque la transferencia era de 2 bytes esporádicos. En el TP Final la Debug Unit transmite volcados completos (32 registros de 32 bits, latches de las etapas del pipeline y memoria) tanto en ejecución paso a paso como al finalizar. A 19200 baud cada volcado introduciría una latencia perceptible; 115200 baud multiplica la velocidad por 6 y es soportado nativamente por el puente USB-serie de la Basys 3 y la PC.

### 2.2 Cálculo del divisor y error por truncado

En [`baud_rate_generator.v`](../rtl/baud_rate_generator.v), el divisor entero se calcula como:

$$\text{BAUD\_DIV} = \frac{f_{\text{clk}}}{\text{BAUD\_RATE} \times \text{OVERSAMPLE}}$$

1. **Divisor ideal:**
   $$N_{\text{ideal}} = \frac{100.000.000}{115.200 \times 16} = \frac{100.000.000}{1.843.200} \approx 54,25347$$

2. **Divisor entero en hardware:**
   Al ser división entera en Verilog (`localparam integer BAUD_DIV = ...`), el valor se trunca a:
   $$N = 54$$
   (Genera un contador de `BAUD_DIV_WIDTH = $clog2(54) = 6` bits, contando de 0 a 53).

3. **Baud rate real resultante:**
   $$\text{Baud}_{\text{real}} = \frac{100.000.000}{54 \times 16} = \frac{100.000.000}{864} \approx 115.740,74\text{ baud}$$

4. **Error porcentual relativo:**
   $$\text{Error} = \frac{115.740,74 - 115.200}{115.200} \times 100\% \approx +0,47\%$$

### 2.3 Justificación de tolerancia

- La tolerancia estándar admisible para comunicaciones UART asincrónicas (8N1: 1 bit start, 8 datos, 1 stop) es de aproximadamente **$\pm 2\%$ a $\pm 3\%$**.
- Como el receptor se resincroniza en el flanco de bajada del bit de *Start*, el peor caso de desvío temporal acumulado ocurre en el muestreo del bit de *Stop* ($9,5$ periodos de bit):
  $$\text{Deriva acumulada} = 9,5 \times 0,47\% \approx 4,46\% \text{ de un bit}$$
  Dado que el muestreo de cada bit se realiza en su punto medio (con un margen de tolerancia de $\pm 50\%$), una deriva del $4,5\%$ garantiza un enlace completamente robusto y sin errores de recepción.

> [!NOTE]
> Si en la Fase 7 se incorpora un *Clock Wizard* que modifique la frecuencia de reloj del sistema (ej. para relajar timing del pipeline), se deberá recalcular este divisor y verificar que el error se mantenga dentro del margen admisible.


### 2.4 Sincronizador de `rx` en un módulo propio

- **Qué se decidió:** El par de flip-flops con `ASYNC_REG` que en TP2 estaba
  escrito dentro de `top.v` pasa a [`sync_2ff.v`](../rtl/sync_2ff.v) (con su
  testbench `sim/tb_sync_2ff.v`). El top del TP final lo instancia entre el pin
  `rx` y `uart_rx`.
- **Por qué:** Copiando solo `uart_rx.v` el sincronizador se perdía sin que
  nada fallara en simulación (en simulación no hay metaestabilidad). Como
  módulo propio no se puede olvidar y se puede reutilizar para cualquier otra
  entrada asincrónica (botones). Arranca en 1 en reset para no simular un
  *start bit*.

### 2.5 Sin FIFO en la salida: la Debug Unit espera la bandera

- **Qué se decidió:** `interface_tx` queda como está (buffer de un solo byte).
  La Debug Unit manda un byte con `o_wr` solo cuando `i_tx_full = 0` y espera
  a que se libere para mandar el siguiente.
- **Por qué:**
  - Un FIFO **no hace más rápido el volcado**: el cuello de botella es la línea
    serie (10 bits × 8,64 µs ≈ 86,4 µs por byte a 115200, unos 11,5 KB/s). Con
    un buffer de un byte, entre el `tx_done` de un byte y el *start bit* del
    siguiente pasan unos pocos ciclos de clock, contra 8640 ciclos que dura el
    byte: la línea queda ocupada prácticamente todo el tiempo.
  - Lo único que daría un FIFO es liberar a la Debug Unit mientras se
    transmite, y no tiene nada más que hacer: durante el volcado el pipeline
    está congelado (regla 3 del modelo comando → respuesta en `PLAN.md`).
  - Menos hardware y menos casos para verificar (FIFO lleno/vacío, BRAM o
    registros).
- **Cuándo revisarlo:** si más adelante la Debug Unit necesitara responder un
  comando mientras transmite, o si el volcado se armara en ráfagas desde una
  memoria con latencia.

### 2.6 Qué se reutiliza del TP2 y qué se toma como base

| Módulo (TP2)          | Decisión                    | Motivo                                                                 |
| --------------------- | --------------------------- | ---------------------------------------------------------------------- |
| `uart_rx`, `uart_tx`  | Reutilizar tal cual         | Probados; los testbenches pasan en `TP-FINAL/sim/`                     |
| `interface_rx`/`_tx`  | Reutilizar tal cual         | Idem; sin FIFO (§2.5)                                                  |
| `baud_rate_generator` | Reutilizar, 115200 por defecto | §2.1–2.3                                                            |
| sincronizador en `top`| Extraer a `sync_2ff`        | §2.4                                                                   |
| `loader_uart`         | Base para la Debug Unit     | Ver abajo; no se copia a `TP-FINAL/rtl/`                               |
| `result_sender`       | Base para la Debug Unit     | Ver abajo; no se copia a `TP-FINAL/rtl/`                               |
| `top`, `ALU`, `reg_bank`, `load_ctrl`, `debounce` | No se copian | Son del TP2 (switches, ALU de MIPS); la ALU de RISC-V se adapta en su propia issue desde `TP2/rtl/ALU.v` |

Los módulos reutilizados **mantienen sus nombres de TP2** (`D_BIT`, `in_rx`,
`tx_start`, etc.) porque se usan sin cambios (§1.1).

**Qué se toma de `loader_uart` (lado recepción):**

- El handshake con `interface_rx`: esperar `i_rx_empty = 0`, usar `i_r_data`
  y pulsar `o_rd` en ese mismo ciclo para liberar el buffer.
- El esquema "primer byte = comando, siguientes = datos" (`WAIT_CMD` →
  `WAIT_VALUE`), que se generaliza a comandos con una cantidad de bytes de
  argumento que depende del comando (ej. carga de programa).

**Qué se toma de `result_sender` (lado transmisión):**

- El handshake con `interface_tx`: `o_wr = !i_tx_full` en la lógica de salida
  y avance de estado en el mismo ciclo en que se escribe, así cada byte se
  envía exactamente una vez.
- La idea de la "foto": los datos a enviar quedan fijos mientras dura el
  envío. En el TP final esto lo garantiza el pipeline congelado.
- La secuencia fija `SEND_RESULT` → `SEND_STATUS` se reemplaza por **un único
  estado de envío con contadores** (byte dentro de la palabra e índice de
  registro / latch / dirección de memoria) para recorrer el volcado en el
  orden fijo de `docs/protocolo.md`.

**Qué no se toma:** el disparo "cuando cambia el resultado" de
`result_sender` (modelo a demanda) y las salidas atadas a la ALU de
`loader_uart` (`o_enb_reg_A`/`_B`/`_OP`).

De ambos se mantiene la FSM en 3 bloques de §1.3.

---

## 3. Pipeline

### 3.1 Condición de salto: comparador dedicado, sin Zero en la ALU

- **Qué se decidió:** `beq` y `bne` se resuelven con un comparador de igualdad
  propio (`eq = (rs1 == rs2)`), separado de la ALU. La ALU **no** tiene salida
  `o_zero`. El comparador toma los operandos **después** de los muxes de
  forwarding, como en el diagrama de `PLAN.md`.

  ```verilog
  assign eq          = (rs1_fwd == rs2_fwd);
  assign take_branch = (is_beq & eq) | (is_bne & ~eq);
  assign pc_src      = take_branch | is_jal | is_jalr;
  ```

- **Alternativa descartada:** el datapath de Patterson & Hennessy resta los
  operandos en la ALU y usa `Zero = (resultado == 0)`. Es correcto y ahorra el
  comparador, porque en un `beq` la ALU está libre. Tampoco es un requisito
  de RISC-V, que no define registro de flags: solo pide saltar según
  `rs1 == rs2`.
- **Por qué:**
  - **Camino más corto.** Con Zero, la condición recorre en serie forwarding →
    resta (cadena de carry de 32 bits) → mux de la ALU → detección de cero →
    mux del PC. Con el comparador se evitan la resta y el mux de la ALU. Es una
    expectativa de diseño: se verifica con el reporte de timing de Vivado al
    analizar el camino crítico (consigna, §8).
  - **No ata los saltos a EX.** Si se adelantan a ID para bajar la penalidad de
    2 ciclos a 1, el comparador se puede mover; el Zero no, porque la ALU está
    en EX. Al final se decidió resolverlos en EX (§3.2).
  - **Separa responsabilidades.** La ALU control no necesita un caso para los
    branches, y el comparador se prueba solo.
- **Costo:** un comparador de igualdad de 32 bits, chico frente al resto del
  datapath.
- **Consecuencias:**
  - En `beq`/`bne` el resultado de la ALU no se usa: la unidad de control tiene
    que dejar en 0 la escritura de registros y de memoria.
  - El destino del salto se calcula aparte de la condición: `PC + imm` para
    `beq`, `bne` y `jal`, y `(rs1 + imm)` con el bit 0 en 0 para `jalr`.
- **Cuándo revisarlo:** si se agregan `blt`, `bge`, `bltu` o `bgeu` (fuera de la
  consigna), que necesitan comparar por menor además de por igualdad.

### 3.2 Los saltos se resuelven en EX

- **Qué se decidió:** `beq`, `bne`, `jal` y `jalr` se resuelven los cuatro en
  EX. Mientras tanto IF sigue buscando `PC + 4`, como si el salto no se tomara
  (predicción "no tomado"). Si en EX resulta que el salto se toma, el PC carga
  el destino y se hace flush de IF/ID e ID/EX.
- **Penalidad:** 2 ciclos por cada salto **tomado** (las 2 instrucciones que
  entraron detrás) y 0 ciclos si no se toma. `jal` y `jalr` siempre saltan, así
  que siempre cuestan 2 ciclos.
- **Alternativa descartada:** resolverlos en ID, con 1 ciclo de penalidad.
- **Por qué:**
  - **El ciclo que se gana se pierde en esperas.** En ID los operandos todavía
    pueden no estar listos, así que hace falta un segundo juego de muxes de
    forwarding hacia ID y stalls nuevos: 1 ciclo si la instrucción anterior
    escribe el registro que compara el salto y 2 ciclos si es un load. Es
    justo el caso típico de un loop:

    ```
    loop: addi x1, x1, -1
          bne  x1, x0, loop   # en ID, x1 se está calculando en EX → stall
    ```

  - **Camino crítico.** En ID, leer el banco de registros, pasar por el
    forwarding, comparar 32 bits y elegir el PC quedaría todo en un ciclo. Es
    lo contrario de lo que busca el comparador dedicado (§3.1).
  - **`jalr` necesita `rs1 + imm` con el `rs1` ya adelantado.** En EX eso lo
    hace la ALU, igual que la dirección de un `lw`. En ID haría falta otro
    sumador y otro forwarding solo para `jalr`.
  - **Un solo lugar.** Con los cuatro saltos en EX hay una sola fuente de
    flush. Resolver solo `jal` en ID (no lee registros) ahorraría 1 ciclo por
    `jal`, pero un salto en EX y un `jal` en ID podrían querer cambiar el PC en
    el mismo ciclo, y habría que definir cuál gana.
- **Consecuencias:**
  - El selector del mux del PC sale de EX:
    `pc_src = take_branch | is_jal | is_jalr` (§3.1).
  - Un load seguido de un salto que usa el registro cargado no necesita nada
    nuevo: lo cubre el stall de load-use de siempre (1 ciclo) y después el
    forwarding desde MEM/WB. La unidad de riesgos tiene que contar como
    lecturas el `rs1` y el `rs2` de `beq`/`bne` y el `rs1` de `jalr`.
  - El flush tiene prioridad sobre el stall de load-use y sobre el HALT (§3.3):
    lo que está en IF e ID detrás de un salto tomado se descarta siempre.
- **Cuándo revisarlo:** si con el pipeline andando se quiere bajar la
  penalidad. El comparador ya es un módulo aparte (§3.1), así que moverlo a ID
  es un cambio localizado.

### 3.3 HALT: se detecta en ID y el programa termina cuando llega a WB

- **Qué se decidió:**
  1. La unidad de control reconoce el HALT en ID (la codificación se elige en
     otra issue; este mecanismo sirve para cualquiera).
  2. Cuando el HALT pasa de ID a EX se pone en 1 un flip-flop `halted`. A
     partir de ahí el PC queda congelado e IF/ID carga burbujas (NOP): detrás
     del HALT no entra ninguna instrucción. La Debug Unit lo lee para pasar de
     CONTINUO a VACIADO.
  3. El HALT sigue viajando como una instrucción más (EX → MEM → WB), con
     RegWrite y MemWrite en 0. Las instrucciones que van adelante terminan
     normalmente.
  4. Cuando el HALT llega a MEM/WB, todas las anteriores ya escribieron su
     resultado: el pipeline está vacío. Se pone en 1 un segundo flip-flop,
     `o_halt`, que va a la Debug Unit (pasa de VACIADO a VOLCADO).
  5. Los dos flip-flops quedan en 1 hasta el reset del pipeline (después de
     cargar un programa).
- **La trampa: un HALT en el camino equivocado.** Con los saltos en EX (§3.2),
  la instrucción que sigue a un salto ya está en ID cuando el salto se
  resuelve:

  ```
  loop: addi x1, x1, -1
        bne  x1, x0, loop   # en EX: se toma
        halt                # en ID en ese mismo ciclo: hay que descartarlo
  ```

  Por eso el HALT en ID cuenta solo si en ese ciclo no hay flush ni stall:
  `halt_accept = is_halt_id & ~flush & ~stall`. Con stall el HALT se queda en
  ID y se acepta en el ciclo en que sale. Prioridad: flush > stall > HALT.
- **Alternativa descartada:** detectarlo recién en WB. El PC seguiría
  avanzando y entrarían 3 instrucciones de después del HALT. Cuando el HALT
  llega a WB, la de MEM ya escribió la memoria si es un store: código que no
  tenía que ejecutarse dejaría efectos. Habría que borrarlas o pedir NOPs
  después del HALT en cada programa.
- **Por qué:**
  - Cumple lo que pide la consigna: el pipeline queda vacío al terminar, en
    modo continuo y en paso a paso.
  - `o_halt` se activa en el ciclo exacto en que todo terminó, sin
    contadores en la Debug Unit.
  - Que las dos banderas queden fijas en 1 hace que la Debug Unit no tenga que
    verlas en un ciclo exacto. Un nuevo comando de ejecutar o de paso después
    del final no hace nada: el PC sigue congelado.
- **Costo:** 2 flip-flops y la condición `halt_accept` en la lógica de stall.
- **Consecuencias:**
  - En paso a paso los ciclos siguen hasta que el HALT llega a WB. El volcado
    puede incluir `o_halt` para que la interfaz muestre "programa terminado".
  - La lógica de stall/flush de IF/ID y del PC se define junto con la estrategia
    de riesgos, con esta prioridad.
  - Si se elige HALT = `0x00000000` (la palabra toda en cero no es una
    instrucción válida de RISC-V), la memoria que no se cargó vale HALT y un
    programa que se queda sin instrucciones se frena solo. Queda como idea para
    la elección de la codificación y la pregunta "¿qué pasa si no hay HALT?".
- **Cuándo revisarlo:** si se agrega alguna otra instrucción que tenga que
  vaciar el pipeline antes de actuar.

### 3.4 Memorias: arreglos inferidos en Verilog, con lectura combinacional

- **Qué se decidió:** la memoria de programa y la de datos se escriben como
  arreglos de Verilog (`reg [31:0] mem [0:DEPTH-1]`) con **escritura
  sincrónica y lectura combinacional**. Vivado las arma como RAM distribuida
  (LUTRAM). **No** se usa el IP Block Memory Generator. El tamaño es un
  parámetro (`DEPTH`, en palabras de 32 bits). Propuesta: 256 palabras (1 KB)
  cada una. El valor final se fija con el protocolo, porque define cuántos bits
  de dirección viajan por la UART.

  | Memoria   | Escritura                                  | Lectura                                  |
  | --------- | ------------------------------------------ | ---------------------------------------- |
  | Programa  | Debug Unit (estado CARGA)                  | pipeline (PC, en IF)                     |
  | Datos     | pipeline (stores, en MEM)                  | pipeline (loads, en MEM) + Debug Unit (volcado) |

- **Alternativa descartada:** IP Block Memory (Block RAM).
- **Por qué:**
  - **Se simula con Icarus.** Todos los testbenches corren con `iverilog`, y
    los modelos de simulación del IP de Xilinx no se simulan fácil ahí. Un
    arreglo de Verilog se simula en cualquier lado y se puede cargar con
    `$readmemh` para probar el pipeline sin la UART.
  - **El pipeline queda como en el libro.** Con lectura combinacional la
    instrucción sale en IF y el dato en MEM. La Block RAM lee en el flanco (un
    ciclo de latencia), así que su registro de salida pasa a funcionar como
    IF/ID (o MEM/WB). Eso complica el stall, el flush, el enable del paso a
    paso (la BRAM también tendría que congelarse) y el volcado de los latches.
  - **Son chicas.** Con 256 palabras cada una usan unos cientos de LUTs de las
    20.800 de la placa (del orden del 1 o 2 %). La Block RAM conviene a partir
    de varios KB.
  - La consigna sugiere investigar los IP cores: se evaluó y se descartó por
    los motivos de arriba.
- **Cómo accede la Debug Unit (sin muxes):**
  - **Memoria de programa:** tiene un puerto de escritura propio para la Debug
    Unit y uno de lectura para el PC. El pipeline nunca la escribe, y la carga
    se hace con el pipeline detenido, así que no se pisan.
  - **Memoria de datos:** un puerto de lectura/escritura para MEM y un segundo
    puerto **solo de lectura** para el volcado. Se prefiere al mux en la
    dirección porque no hace falta una señal de "modo" y la Debug Unit no puede
    cambiar lo que ve el pipeline. Es el mismo criterio que el tercer puerto de
    lectura del banco de registros.
- **Consecuencias:**
  - **Sin reset en los arreglos.** Si se limpian con un `for` en el reset,
    Vivado los arma con flip-flops (8192 por memoria, más los muxes) en vez de
    LUTRAM. Al configurar la FPGA arrancan en 0. Si hace falta vaciar la
    memoria al reprogramar, la Debug Unit escribe ceros.
  - **Memoria de datos en 4 bancos de 1 byte**, con un enable de escritura por
    byte, así `sb` y `sh` no pisan el resto de la palabra. Recortar y extender
    el signo de `lb`, `lh`, `lbu` y `lhu` se hace en la etapa MEM, fuera de la
    memoria.
  - Las memorias se indexan por palabra: `PC[ADDR+1:2]` en la de programa y
    `dirección[ADDR+1:2]` en la de datos, donde `dirección[1:0]` elige el byte.
    Los bits altos se ignoran, así que un PC que pasa del final vuelve al
    principio (relevante para "¿qué pasa si no hay HALT?").
- **Cuándo revisarlo:** si las memorias tienen que crecer a varios KB, o si en
  la Fase 7 la lectura de memoria aparece en el camino crítico. En ese caso,
  Block RAM con su salida haciendo de latch.
